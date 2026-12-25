// Vercel serverless function: appends one line to feedbacks.txt in the GitHub repo.
// Needs env vars (set by the project owner in Vercel): GITHUB_TOKEN (fine-grained, Contents: read/write on this repo only),
// GITHUB_REPO (owner/name), optional FEEDBACK_BRANCH (default "feedback") and GITHUB_API_URL (for tests).
const hits = new Map();   // best-effort rate limit (per warm instance)

module.exports = async (req, res) => {
  res.setHeader("Cache-Control", "no-store");
  if (req.method !== "POST") { res.setHeader("Allow", "POST"); return res.status(405).json({ error: "POST only" }); }
  const { GITHUB_TOKEN, GITHUB_REPO } = process.env;
  const branch = process.env.FEEDBACK_BRANCH || "feedback";
  const api = process.env.GITHUB_API_URL || "https://api.github.com";
  if (!GITHUB_TOKEN || !GITHUB_REPO) return res.status(503).json({ error: "Feedback is not configured yet (owner: set GITHUB_TOKEN and GITHUB_REPO in Vercel)." });

  const ip = String(req.headers["x-forwarded-for"] || "").split(",")[0].trim() || "?";
  const now = Date.now(), recent = (hits.get(ip) || []).filter(t => now - t < 600000);
  if (recent.length >= 5) return res.status(429).json({ error: "Too many messages, try again in a few minutes." });
  recent.push(now); hits.set(ip, recent); if (hits.size > 500) hits.clear();

  let body = req.body; if (typeof body === "string") { try { body = JSON.parse(body); } catch { body = null; } }
  let text = body && typeof body.text === "string" ? body.text : "";
  text = text.replace(/[\u0000-\u0008\u000b-\u001f\u007f]/g, "").replace(/\s*\n\s*/g, " \\n ").trim().slice(0, 1000);
  if (!text) return res.status(400).json({ error: "Empty feedback." });
  const line = new Date().toISOString() + " | " + text + "\n";

  const url = api + "/repos/" + GITHUB_REPO + "/contents/feedbacks.txt";
  const h = { Authorization: "Bearer " + GITHUB_TOKEN, Accept: "application/vnd.github+json", "User-Agent": "coding-assistant-feedback", "Content-Type": "application/json" };
  try {
    for (let attempt = 0; attempt < 3; attempt++) {
      let sha, old = "";
      const g = await fetch(url + "?ref=" + encodeURIComponent(branch), { headers: h });
      if (g.ok) { const j = await g.json(); sha = j.sha; old = Buffer.from(j.content || "", "base64").toString("utf8"); }
      else if (g.status !== 404) return res.status(502).json({ error: "Could not read feedbacks.txt (GitHub " + g.status + ")." });
      const put = await fetch(url, { method: "PUT", headers: h, body: JSON.stringify({
        message: "Add feedback", branch, sha, content: Buffer.from(old + line, "utf8").toString("base64"),
        committer: { name: "feedback-bot", email: "feedback-bot@users.noreply.github.com" } }) });
      if (put.ok) return res.status(200).json({ ok: true });
      if (put.status !== 409 && put.status !== 422) return res.status(502).json({ error: "Could not save feedback (GitHub " + put.status + ")." });
    }
    return res.status(503).json({ error: "Busy, please try again." });
  } catch (e) { return res.status(502).json({ error: "Could not reach GitHub." }); }
};

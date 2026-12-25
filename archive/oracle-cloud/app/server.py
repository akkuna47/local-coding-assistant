"""
Tiny web front-end for a local Ollama coding assistant (standard library only).

Listens on 127.0.0.1 only. Put a reverse proxy with HTTPS + login (Caddy, see setup.sh)
in front of it. Never expose this port or Ollama's port directly to the internet.
"""
import json
import os
import re
import threading
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

OLLAMA = os.environ.get("OLLAMA_URL", "http://127.0.0.1:11434")
HOST = os.environ.get("APP_HOST", "127.0.0.1")
PORT = int(os.environ.get("APP_PORT", "8000"))
NUM_CTX = int(os.environ.get("NUM_CTX", "8192"))
HERE = Path(__file__).parent

# Auto routing: complex work -> bigger model, quick work -> faster model.
HEAVY_PREFS = ["qwen2.5-coder:14b", "qwen2.5-coder"]
QUICK_PREFS = ["qwen2.5-coder:7b", "qwen2.5-coder"]
HEAVY = re.compile(
    r"refactor|architect|multi[- ]?file|multiple files|application|full app|project|framework|"
    r"debug|bug|race condition|optimi[sz]e|security|review|algorithm|design|\bui\b|dashboard|"
    r"rest api|database|migrate|integrate|complex|unit tests?", re.I)

SYSTEM = """You are an expert software engineer. Write complete, working, runnable code.
Rules:
- Put EVERY file in its own fenced code block whose info string is: <language> filename=<relative/path>
  Example:
  ```python filename=main.py
  print("hi")
  ```
- Always output full file contents, never snippets or '...' placeholders.
- Briefly explain (2-4 lines) before the code. Include a requirements.txt if third-party packages are needed.
- When asked for unit tests, write them in test_*.py files and prefer the standard unittest module.
- When asked to fix an error, return the corrected full files."""

BUSY = threading.Semaphore(1)  # one generation at a time: the CPU can't do more
MAX_BODY = 300_000
MAX_MESSAGES = 40
MAX_CHARS = 120_000


def installed_models():
    with urllib.request.urlopen(OLLAMA + "/api/tags", timeout=5) as r:
        return [m["name"] for m in json.load(r)["models"] if "embed" not in m["name"]]


def pick_model(task, installed):
    heavy = len(task) > 400 or HEAVY.search(task) is not None
    for pref in (HEAVY_PREFS if heavy else QUICK_PREFS):
        for name in installed:
            if name.startswith(pref):
                return name, "complex task" if heavy else "quick task"
    return installed[0], "only model available"


class Handler(BaseHTTPRequestHandler):
    server_version = "coder"
    sys_version = ""

    def log_message(self, fmt, *args):  # keep logs free of request bodies
        print("%s %s" % (self.address_string(), fmt % args), flush=True)

    def _json(self, code, obj):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path in ("/", "/index.html"):
            body = (HERE / "index.html").read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("X-Frame-Options", "DENY")
            self.send_header("Referrer-Policy", "no-referrer")
            self.send_header("Content-Security-Policy",
                             "default-src 'self'; style-src 'unsafe-inline'; "
                             "script-src 'unsafe-inline'; connect-src 'self'; img-src data:")
            self.end_headers()
            self.wfile.write(body)
        elif self.path == "/api/models":
            try:
                self._json(200, {"models": installed_models()})
            except Exception:
                self._json(502, {"error": "Ollama is not reachable"})
        elif self.path == "/healthz":
            self._json(200, {"ok": True})
        else:
            self._json(404, {"error": "not found"})

    def do_POST(self):
        if self.path != "/api/chat":
            return self._json(404, {"error": "not found"})
        try:
            n = int(self.headers.get("Content-Length", "0"))
            if n <= 0 or n > MAX_BODY:
                return self._json(413, {"error": "request too large"})
            req = json.loads(self.rfile.read(n))
            msgs = req["messages"]
            assert isinstance(msgs, list) and 0 < len(msgs) <= MAX_MESSAGES
            clean = []
            for m in msgs:
                assert m["role"] in ("user", "assistant") and isinstance(m["content"], str)
                clean.append({"role": m["role"], "content": m["content"]})
            assert sum(len(m["content"]) for m in clean) <= MAX_CHARS
            assert clean[-1]["role"] == "user"
        except Exception:
            return self._json(400, {"error": "bad request"})

        try:
            installed = installed_models()
        except Exception:
            return self._json(502, {"error": "Ollama is not reachable"})
        if not installed:
            return self._json(503, {"error": "no models installed"})
        wanted = req.get("model", "auto")
        if wanted == "auto":
            model, why = pick_model(clean[-1]["content"], installed)
        elif wanted in installed:
            model, why = wanted, "chosen by you"
        else:
            return self._json(400, {"error": "unknown model"})

        if not BUSY.acquire(blocking=False):
            return self._json(429, {"error": "Busy with another request. Try again shortly."})
        upstream = None
        try:
            payload = json.dumps({
                "model": model, "stream": True,
                "messages": [{"role": "system", "content": SYSTEM}] + clean,
                "options": {"temperature": 0.2, "num_ctx": NUM_CTX},
            }).encode()
            upstream = urllib.request.urlopen(urllib.request.Request(
                OLLAMA + "/api/chat", data=payload, headers={"Content-Type": "application/json"}),
                timeout=600)
            self.send_response(200)
            self.send_header("Content-Type", "application/x-ndjson")
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self._send({"model": model, "why": why})
            for line in upstream:
                if not line.strip():
                    continue
                msg = json.loads(line).get("message", {})
                if msg.get("thinking"):
                    self._send({"th": 1})
                if msg.get("content"):
                    self._send({"t": msg["content"]})
            self._send({"done": True})
        except (BrokenPipeError, ConnectionResetError):
            pass  # browser left; closing upstream below cancels generation
        except Exception as e:
            try:
                self._send({"error": "generation failed: " + type(e).__name__})
            except Exception:
                pass
        finally:
            if upstream:
                upstream.close()
            BUSY.release()

    def _send(self, obj):
        self.wfile.write(json.dumps(obj).encode() + b"\n")
        self.wfile.flush()


if __name__ == "__main__":
    print(f"Serving on http://{HOST}:{PORT} -> Ollama at {OLLAMA}", flush=True)
    ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()

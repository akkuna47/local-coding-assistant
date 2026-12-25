# Coding Assistant (web page + your own Ollama)

The page is static (hosted on Vercel or any static host). All AI work happens in **your browser talking to Ollama on your own computer**. Your prompts and code never pass through the host.

## For each user (once)

1. Install Ollama from https://ollama.com and start it.
2. Install a coding model (7B needs ~5 GB disk, 8 GB+ RAM):
   ```
   ollama pull qwen2.5-coder:7b
   ```
   Optional for harder tasks (16 GB+ RAM): `ollama pull qwen2.5-coder:14b`
3. Allow the page to talk to Ollama (this is the live page address, no trailing slash):
   - **Windows (PowerShell):** `setx OLLAMA_ORIGINS "https://coding-assistant-taupe.vercel.app"`
   - **Mac (Terminal):** `launchctl setenv OLLAMA_ORIGINS "https://coding-assistant-taupe.vercel.app"`
   Then quit Ollama completely (tray / menu bar icon) and start it again.
4. Open the page in **Chrome or Edge**. If the browser asks to allow access to local network devices, click **Allow**. The status line should say "Ollama connected".

Safari blocks this kind of local access and is not supported. The Mac steps have not been tested on a real Mac yet.

## What the page does
Chat for code requests, **attach or drag-and-drop code files to fix** (up to 2000 lines in total; corrected files come back under the same names), automatic or manual model choice (the model list refreshes when you return to the tab), streaming with a "thinking" indicator, file cards with Copy / Download, Download all as a ZIP, New chat, Stop.

## Chats, timing and feedback
- **Saved chats** are listed on the left (kept only in this browser; click one to reopen it, x to delete it, "+ New chat" to start fresh).
- A small ghost typing at a keyboard shows the assistant is working, with a live clock. When a reply ends it shows the total time, the time to first output and tokens per second.
- **Send feedback** (bottom left) appends one line to `feedbacks.txt` on the `feedback` branch of the GitHub repo. The repo is public, so feedback is publicly readable.

## Speed tips (CPU-only laptops)
Generation is limited by memory bandwidth, roughly 5 tokens/s for a 7B model; thread tuning made no real difference. What helps: keep models loaded (the page asks Ollama to keep them for 30 minutes), use a smaller model for simple tasks, ask for one file or function at a time, keep chats short (New chat per task), and avoid the large thinking model unless needed (Auto no longer picks it first).

## Enabling feedback (owner only)
1. Create the branch once: `git push origin main:feedback`.
2. On GitHub create a fine-grained token limited to this repository with **Contents: Read and write**.
3. In Vercel, Project, Settings, Environment Variables add `GITHUB_TOKEN` (the token), `GITHUB_REPO` = `akkuna47/local-coding-assistant`, `FEEDBACK_BRANCH` = `feedback`, then redeploy. Until then the Feedback button says it is not configured.

## Notes on attached files
Files are read in your browser and sent only to your own Ollama. Big files need a lot of memory and time on a CPU laptop: the model must also write the corrected file back, so 300-500 lines is comfortable and near 2000 lines is slow and may be cut off. The page warns when a reply may not fit.

## Running Python and tests in the page
Python files in a reply get a **Run** button, and replies that include `test_*.py` files get **Run tests** (unittest). If something fails, **Ask assistant to fix this** sends the error output back and you get corrected files.

How it works: the page downloads Python (Pyodide, about 10 MB, from the jsDelivr CDN, only the first time) and runs your code inside a sandboxed Web Worker in your browser. Your code is not sent anywhere. Limits:
- Python only. A run is stopped after 30 seconds. `input()` is not available (it ends with an EOFError).
- No network, no web servers (Flask and similar cannot run), no GUI windows, and files are temporary.
- Only packages that ship with Pyodide (numpy, pandas and others) load automatically; other `pip` packages do not.
- Only `unittest` tests are supported, not pytest.
- It uses every file seen in the chat (attached ones and the assistant's), so tests can import your attached code.

## What still needs the command-line tool (`coder.py`)
Running other languages, running with real packages or a real network, opening files in VS Code, and the fully automatic test-and-fix loop (`/test`).

## Deploying to Vercel (owner only)
The `web` folder is the whole site (`index.html`, `vercel.json`). Deploy it as a static project with no build step. `vercel.json` adds security headers and limits the page to connecting only to local Ollama. Vercel's free Hobby plan is for non-commercial use: check Vercel's terms before company-wide use, or host the same folder on GitHub Pages or Cloudflare Pages.

## Troubleshooting
- **"Ollama not found":** Ollama isn't running, or the browser blocked local access. Start Ollama, allow the browser prompt, press Retry.
- **"Ollama found, but this page is not allowed yet":** do step 3 and restart Ollama.
- **No model installed:** do step 2.
- **Slow replies:** normal on CPU-only laptops. Use New chat for each task.

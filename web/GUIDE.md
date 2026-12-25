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

## Notes on attached files
Files are read in your browser and sent only to your own Ollama. Big files need a lot of memory and time on a CPU laptop: the model must also write the corrected file back, so 300-500 lines is comfortable and near 2000 lines is slow and may be cut off. The page warns when a reply may not fit.

## What it cannot do (use the command-line tool `coder.py` instead)
Run code or tests, auto-fix failing tests, open files in VS Code. A browser cannot do these.

## Deploying to Vercel (owner only)
The `web` folder is the whole site (`index.html`, `vercel.json`). Deploy it as a static project with no build step. `vercel.json` adds security headers and limits the page to connecting only to local Ollama. Vercel's free Hobby plan is for non-commercial use: check Vercel's terms before company-wide use, or host the same folder on GitHub Pages or Cloudflare Pages.

## Troubleshooting
- **"Ollama not found":** Ollama isn't running, or the browser blocked local access. Start Ollama, allow the browser prompt, press Retry.
- **"Ollama found, but this page is not allowed yet":** do step 3 and restart Ollama.
- **No model installed:** do step 2.
- **Slow replies:** normal on CPU-only laptops. Use New chat for each task.

# Local Coding Assistant

A free coding assistant that runs on your own computer with [Ollama](https://ollama.com). It keeps working without any paid AI service. It has two parts:

| Part | What it is | Best for |
|---|---|---|
| **Web page** (`web/`) | A static chat page (hosted on Vercel) that talks to the Ollama on *your* laptop. Prompts never leave your machine. | Quick chat, fix attached files, run Python and unittest tests in the browser, download results |
| **CLI agent** (`coder.py`) | Python script (standard library only). Writes code, saves files, opens them in VS Code, **runs and tests it in Python, JavaScript, TypeScript, PowerShell, Go, Java, C# and Rust**, and auto-fixes failures (`/run`, `/test`). | Full workflow, fully offline |

**Live web page:** https://coding-assistant-taupe.vercel.app (needs Ollama on your own laptop, see below)

## Quick start (any laptop)

1. Install Ollama from https://ollama.com and start it.
2. Install the models. Model files are too large for git, so this repo lists them in [`models.txt`](models.txt) and downloads them for you.
   - Windows: `.\install-models.ps1` (add `-Full` for the large optional models)
   - Mac/Linux: `./install-models.sh` (add `--full` for the large optional models)
3. Use it:
   - **CLI:** `python coder.py` (Python 3.9+, no packages needed). Details in [`SETUP.md`](SETUP.md).
   - **Web page:** follow [`web/GUIDE.md`](web/GUIDE.md) (one setting so Ollama accepts the page, then open the page in Chrome or Edge).

## Models
See [`models.txt`](models.txt). Core model: `qwen2.5-coder:7b` (about 5 GB, 8 GB+ RAM). Optional larger models are for 16 GB+ machines. Nothing picks a default for you: both the CLI and the page choose a model per task from what is installed.

## Repository layout
```
README.md             this file
SETUP.md              full setup for a new laptop (includes CLI details)
coder.py              CLI agent
models.txt            model list
install-models.ps1    model installer (Windows)
install-models.sh     model installer (Mac/Linux)
web/                  static web page + Vercel config + user guide
archive/oracle-cloud/ earlier plan: host everything on an Oracle Cloud VM (not used, kept for reference)
```

## Deploying the web page
The `web/` folder is the whole site (no build step). It is deployed from this repo on Vercel at the address above; pushes to `main` redeploy it. To deploy your own copy, on Vercel: import this repo, set **Root Directory** to `web`, framework **Other**, and deploy. Vercel's free Hobby plan is non-commercial; check its terms before company-wide use.

## Notes
- AI-generated code must be reviewed before use.
- The web page only connects to `127.0.0.1:11434` (local Ollama); see `web/vercel.json`.
- Mac steps are untested so far.

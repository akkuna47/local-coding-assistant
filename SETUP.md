# Local Coding Agent: Setup Guide for a New Laptop

A free, offline coding agent: you describe what you want, a local AI model (via Ollama) writes the code, saves it to a project folder, and opens it in VS Code. It can also write and run unit tests.

Everything runs on your own machine. No account, no internet needed after setup.

---

## What you need

| Piece | Purpose |
|---|---|
| **Ollama** | Runs AI models locally |
| **A coding model** (e.g. `qwen2.5-coder`) | Writes the code |
| **Python 3.10+** | Runs the agent script (no extra packages needed) |
| **VS Code** (optional) | Opens generated code. Falls back to Notepad |
| **`coder.py`** | The agent script (full source in the Appendix) |

---

## Step 0: Check company policy

Before installing, confirm that your company's IT policy allows installing Ollama and downloading AI models. Model downloads are multi-GB.

---

## Step 1: Check the new laptop's specs

```powershell
Get-CimInstance Win32_ComputerSystem | Select-Object TotalPhysicalMemory
Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores
Get-CimInstance Win32_VideoController | Select-Object Name,AdapterRAM
Get-PSDrive C | Select-Object Free
nvidia-smi
```

(`nvidia-smi` only works if the laptop has an NVIDIA GPU.)

**Pick a model size from this table:**

| Your hardware | Recommended model |
|---|---|
| CPU only, 16 GB RAM | 7B (about 4-5 GB), e.g. `qwen2.5-coder:7b` |
| CPU only, 32 GB RAM | 7B daily, 14B for harder tasks (about 9 GB) |
| NVIDIA GPU, 8 GB VRAM | 7B-8B, fast |
| NVIDIA GPU, 12-16 GB VRAM | 14B, fast |
| NVIDIA GPU, 24 GB+ VRAM | 32B, good quality |

Rules of thumb:
- Model must fit in RAM (or VRAM, if on GPU) with a few GB to spare.
- No dedicated GPU means everything runs on the CPU, which is much slower (roughly 2-7 tokens/second for 7B-14B models).
- Keep free disk space of at least 2x the model size.

---

## Step 2: Install Ollama

Download the installer from **https://ollama.com/download** and run it, or:

```powershell
winget install Ollama.Ollama
```

Verify:

```powershell
ollama -v
```

Ollama runs in the background (tray icon). If it isn't running, start it with `ollama serve`.

---

## Step 3: Download a coding model

```powershell
ollama pull qwen2.5-coder
```

Optional extras (pick by hardware, see Step 1):

```powershell
ollama pull qwen2.5-coder:14b
ollama pull deepseek-coder:6.7b
```

Check what is installed:

```powershell
ollama list
```

Browse newer models at **https://ollama.com/library** (filter by "coding" or "tools"). Check the download size first.

Quick test that the model works:

```powershell
ollama run qwen2.5-coder "write a python function that reverses a string"
```

(Type `/bye` to leave the chat.)

---

## Step 4: Install Python and VS Code

```powershell
winget install Python.Python.3.13
winget install Microsoft.VisualStudioCode
```

Close and reopen PowerShell, then verify:

```powershell
python --version
code --version
```

Optional, for the `/test` feature with pytest (the agent works without it, using `unittest`):

```powershell
pip install pytest
```

---

## Step 5: Put the agent on the new laptop

**Option A (easiest): copy the folder.** Copy your backed-up `local-coder` folder (from OneDrive, USB, etc.) to the new laptop, for example `C:\Users\<you>\local-coder`.

**Option B: rebuild from this guide.** Create the folder and save the code from the **Appendix** as `coder.py`:

```powershell
New-Item -ItemType Directory -Force "$HOME\local-coder"
notepad "$HOME\local-coder\coder.py"   # paste the Appendix code, save
```

---

## Step 6: Run it

```powershell
python $HOME\local-coder\coder.py
```

Or with a task up front, or a different model:

```powershell
python $HOME\local-coder\coder.py "build a CLI todo app in python"
python $HOME\local-coder\coder.py --model qwen2.5-coder:14b   # force one model (default: auto-pick per request)
```

**What happens:**
1. The model writes the code.
2. Files are saved to `local-coder\workspace\project_<timestamp>\`.
3. The project opens in a **new** VS Code window (your other windows are not touched).
4. It offers to run the `.py` file. If it errors, the error goes back to the model to fix.

**Commands at the prompt:**

| Type | Effect |
|---|---|
| Any request | Refines or extends the code |
| `/test` | Writes unit tests, runs them, and lets the model fix failures (up to 3 tries) |
| `exit` | Quit |
| `Ctrl+C` | Cancel |

---

## Step 7: Verify the whole setup

```powershell
$env:CODER_NO_EDITOR="1"
python $HOME\local-coder\coder.py "write fizzbuzz.py that prints FizzBuzz for 1 to 15"
```

Expected: the model replies with a code block, then `Saved: fizzbuzz.py`. Answer `n` to the run prompt, then type `exit`. Then clear the flag:

```powershell
Remove-Item Env:CODER_NO_EDITOR
```

(`CODER_NO_EDITOR=1` stops the script from opening VS Code. Useful for testing.)

---

## Staying up to date

- **Ollama:** it auto-updates from the tray ("Restart to update"), or run `winget upgrade Ollama.Ollama`. Quit Ollama from the tray first. Check with `ollama -v`.
- **Models:** updating Ollama does not update models. Refresh one with `ollama pull <name>`.
- **New models:** `ollama pull <new-model>`, then run the agent with `--model <new-model>`.
- **Free disk space:** `ollama rm <name>` removes a model.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `connection refused` / URL error | Ollama isn't running. Start it from the Start menu or run `ollama serve` |
| `model not found` | Run `ollama pull <name>`. Check exact names with `ollama list` |
| Seems stuck after typing a request | It is probably working. On CPU, the model re-reads the whole conversation first, which can take a minute or more. Start a fresh session for each new task to keep it fast |
| Very slow responses | Use a smaller model, close heavy apps, plug in the charger, use High Performance power mode. Lowering `num_ctx` in `coder.py` from 16384 to 8192 also helps |
| `[no files detected]` | The model didn't use the `filename=` format. Reply: "Use ```python filename=<name> code blocks" |
| `python` not found | Reinstall Python and tick "Add to PATH", then reopen PowerShell |
| Tests fail with `No module named pytest` | Run `pip install pytest`, or ignore it, since the agent falls back to `unittest` |
| Existing VS Code window got replaced | Old script versions used `code -r` (reuse window). The current script uses `code -n` (new window). Your unsaved work lives in `%APPDATA%\Code\Backups`, and reopening the folder restores it |

---

## Limits to remember

- A 7B-14B local model is much weaker than a large cloud model. It is good for scripts, small apps and boilerplate, and weaker at big multi-file projects and subtle bugs.
- The agent generates new files. It does not read or edit your existing codebase.
- It has no internet access. Don't use it for factual or current-events questions.
- Always review generated code and tests before relying on them.

---

## Appendix: `coder.py` (full source)

Save this as `coder.py` if you are not copying the folder.

```python
"""
local-coder: a free, offline coding agent powered by Ollama.

Usage:
    python coder.py                      # interactive
    python coder.py "write a CSV deduper CLI in python"
    python coder.py --model deepseek-coder:6.7b

How it works:
  1. You describe what you want.
  2. The model replies with code in fenced blocks, each tagged with a filename
     (e.g. ```python filename=app.py).
  3. Files are saved into ./workspace/<project>/ and opened in VS Code.
  4. Optionally runs the main script and feeds errors back to the model to self-fix.
  5. Keep chatting to refine ("add logging", "fix the bug", ...).

Only needs Python 3 standard library + a running Ollama (http://localhost:11434).
"""
import argparse
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import urllib.request
from datetime import datetime
from pathlib import Path

OLLAMA = "http://localhost:11434/api/chat"
# No fixed default model: one is chosen per request from what is installed.
# Complex/multi-file/debugging work -> strongest model; small quick tasks -> fastest.
HEAVY_PREFS = ["inkling-2-mini", "qwen2.5-coder:14b", "qwen2.5-coder", "deepseek-coder:6.7b"]
QUICK_PREFS = ["qwen2.5-coder", "deepseek-coder:6.7b", "inkling-2-mini"]
HEAVY = re.compile(
    r"refactor|architect|multi[- ]?file|multiple files|application|full app|project|framework|"
    r"debug|bug|race condition|optimi[sz]e|security|review|algorithm|design|screenshot|image|"
    r"\bui\b|dashboard|rest api|database|migrate|integrate|complex|class(es)? for", re.I)
ROOT = Path(__file__).parent / "workspace"

SYSTEM = """You are an expert software engineer. Write complete, working, runnable code.
Rules:
- Put EVERY file in its own fenced code block whose info string is: <language> filename=<relative/path>
  Example:
  ```python filename=main.py
  print("hi")
  ```
- Always output full file contents, never snippets or '...' placeholders.
- Briefly explain (2-4 lines) before the code. Include a requirements.txt if third-party packages are needed.
- When asked to fix an error, return the corrected full files."""

BLOCK = re.compile(r"```[^\n`]*?filename=([^\s`]+)[^\n`]*\n(.*?)```", re.S)


def chat(model, messages):
    req = urllib.request.Request(
        OLLAMA,
        data=json.dumps({"model": model, "messages": messages, "stream": True,
                         "options": {"temperature": 0.2, "num_ctx": 16384}}).encode(),
        headers={"Content-Type": "application/json"},
    )
    out = []
    thinking = False
    with urllib.request.urlopen(req) as r:
        for line in r:
            if not line.strip():
                continue
            msg = json.loads(line).get("message", {})
            if msg.get("thinking"):  # reasoning models stream thoughts separately
                if not thinking:
                    print("[thinking", end="", flush=True)
                    thinking = True
                print(".", end="", flush=True)
            tok = msg.get("content", "")
            if tok and thinking:
                print("]\n", end="")
                thinking = False
            out.append(tok)
            print(tok, end="", flush=True)
    print()
    return "".join(out)


def save_files(reply, project_dir):
    saved = []
    for name, body in BLOCK.findall(reply):
        p = (project_dir / name).resolve()
        if project_dir.resolve() not in p.parents:  # block path escape
            print(f"[skipped unsafe path: {name}]")
            continue
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(body, encoding="utf-8")
        saved.append(p)
    return saved


def open_in_editor(project_dir, files):
    if os.environ.get("CODER_NO_EDITOR"):
        return
    code = shutil.which("code")
    if code:
        subprocess.Popen([code, "-n", str(project_dir)] + [str(f) for f in files], shell=False)
    else:
        for f in files:
            subprocess.Popen(["notepad.exe", str(f)])


def try_run(project_dir, files):
    """Run the first .py file; return error text or None."""
    py = next((f for f in files if f.suffix == ".py"), None)
    if not py:
        return None
    ans = input(f"Run {py.name} to test it? [y/N] ").strip().lower()
    if ans != "y":
        return None
    try:
        r = subprocess.run([sys.executable, py.name], cwd=project_dir, capture_output=True,
                           text=True, timeout=30, stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        print("[timed out after 30s]")
        return None
    print(r.stdout)
    if r.returncode != 0:
        print(r.stderr)
        return r.stderr
    print("[ran OK]")
    return None


TEST_PROMPT = ("Write unit tests for the code files above using {fw}. Save them as test_*.py "
               "(filename= code blocks, full contents). Cover normal cases, edge cases and errors. "
               "Import from the existing modules; do not redefine the code under test.")
FIX_PROMPT = ("These tests failed. Decide whether the bug is in the CODE or the TEST. "
              "Prefer fixing the code; only change a test if it is genuinely wrong. NEVER weaken, "
              "delete or skip tests just to make them pass. Return full corrected files.\n\n{out}")
MAX_FIX_ROUNDS = 3


def have_pytest():
    return subprocess.run([sys.executable, "-c", "import pytest"],
                          capture_output=True).returncode == 0


def run_tests(project_dir):
    """Run pytest (or unittest as fallback). Returns (passed, output)."""
    has_pytest = have_pytest()
    cmd = ([sys.executable, "-m", "pytest", "-q", "--tb=short"] if has_pytest
           else [sys.executable, "-m", "unittest", "discover", "-v"])
    if not has_pytest:
        print("[pytest not installed - using unittest. Optional: pip install pytest]")
    try:
        r = subprocess.run(cmd, cwd=project_dir, capture_output=True, text=True,
                           timeout=120, stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        return False, "Tests timed out after 120s (possible infinite loop)."
    out = (r.stdout + r.stderr).strip()
    return r.returncode == 0, out[-4000:]  # keep tail to fit model context


def test_cycle(model, messages, project):
    """Generate tests, run them, and let the model fix failures (max rounds)."""
    fw = ("pytest" if have_pytest() else
          "the standard-library unittest module ONLY (pytest is NOT installed; never import pytest)")
    messages.append({"role": "user", "content": TEST_PROMPT.format(fw=fw)})
    first = True
    for round_no in range(MAX_FIX_ROUNDS + 1):
        reply = chat(model, messages)
        messages.append({"role": "assistant", "content": reply})
        files = save_files(reply, project)
        if not files:
            print("[no files detected in reply - stopping]")
            return
        print("\nSaved:", *[f"  {f.relative_to(project)}" for f in files], sep="\n")
        if first:
            open_in_editor(project, files)
            if input("Run the tests now? [y/N] ").strip().lower() != "y":
                return
            first = False
        passed, out = run_tests(project)
        print(out)
        if passed:
            print("\n[ALL TESTS PASSED]")
            return
        if round_no == MAX_FIX_ROUNDS:
            print(f"\n[still failing after {MAX_FIX_ROUNDS} fix attempts - review manually]")
            return
        print(f"\n[tests failed - asking model to fix, attempt {round_no + 1}/{MAX_FIX_ROUNDS}]")
        messages.append({"role": "user", "content": FIX_PROMPT.format(out=out)})


def error_key(err):
    """Last meaningful line of an error, used to spot the same failure repeating."""
    lines = [l.strip() for l in err.strip().splitlines() if l.strip()]
    return lines[-1][:200] if lines else ""


def env_hints(err):
    """Environment-specific hints for errors a small model tends to misdiagnose."""
    low = err.lower()
    hints = []
    if "10013" in low or "forbidden by its access permissions" in low:
        hints.append("This is Windows socket error 10013: that port is blocked or already owned "
                     "by another process (on this PC ports 5000 and 5001 are used by Windows system "
                     "processes). It is NOT a privilege problem. Use a different port such as 8080.")
    if "address already in use" in low or "10048" in low:
        hints.append("The port is already in use. Choose a different, uncommon port (e.g. 8080 or 8765).")
    if "modulenotfounderror" in low or "no module named" in low:
        hints.append("A package is missing. Prefer the standard library, or list the package in "
                     "requirements.txt and say it must be installed with pip first.")
    return hints


def build_fix_prompt(err, repeated):
    parts = [f"Running the program failed. Environment: {platform.system()} {platform.release()}, "
             f"Python {platform.python_version()}.", f"Error output:\n{err}"]
    if repeated:
        parts.append("WARNING: this is the SAME error as your previous attempt, so your last fix did "
                     "not work. Do not repeat it. Re-read the error, state the real root cause in one "
                     "sentence, and try a genuinely different approach.")
    parts += env_hints(err)
    parts.append("Return the corrected full files.")
    return "\n\n".join(parts)


def installed_models():
    """Names of locally installed chat models (embedding models excluded)."""
    try:
        with urllib.request.urlopen(OLLAMA.replace("/chat", "/tags"), timeout=5) as r:
            names = [m["name"] for m in json.load(r)["models"]]
    except Exception:
        sys.exit("Cannot reach Ollama at localhost:11434. Start it with: ollama serve")
    return [n for n in names if "embed" not in n]


def pick_model(task, installed):
    """Choose a model for this request. Heavy/complex -> strongest; small/quick -> fastest."""
    heavy = len(task) > 400 or HEAVY.search(task) is not None
    prefs = HEAVY_PREFS if heavy else QUICK_PREFS
    for pref in prefs:
        for name in installed:
            if name.startswith(pref):
                return name, ("complex task" if heavy else "quick task")
    return installed[0], "fallback (only model available)"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("task", nargs="?")
    ap.add_argument("--model", help="force one model for the whole session (default: auto-pick)")
    args = ap.parse_args()

    installed = installed_models()
    if not installed:
        sys.exit("No models installed. Run: ollama pull qwen2.5-coder")
    forced = args.model
    model = forced or installed[0]

    project = ROOT / datetime.now().strftime("project_%Y%m%d_%H%M%S")
    project.mkdir(parents=True, exist_ok=True)
    print(f"Installed: {', '.join(installed)}")
    print(f"Mode: {'forced -> ' + forced if forced else 'auto (model chosen per request)'}")
    print(f"Project folder: {project}\n"
          "Commands: /test, /model <name>, /model auto, exit\n")

    messages = [{"role": "system", "content": SYSTEM}]
    user = args.task or input("What should I build?\n> ")
    auto_fix = False
    prev_err = None
    while user.strip().lower() not in ("exit", "quit", ""):
        low = user.strip().lower()
        if low.startswith("/model"):
            arg = user.strip()[6:].strip()
            forced = None if arg in ("", "auto") else arg
            print(f"[mode: {'forced -> ' + forced if forced else 'auto'}]")
            user = input("> ")
            continue
        if low == "/test":
            test_cycle(model, messages, project)
            user = input("\nRefine (/test to write+run tests, 'exit' to quit)\n> ")
            continue
        if not auto_fix:  # keep the same model while self-fixing its own error
            if forced:
                model, why = forced, "forced"
            else:
                model, why = pick_model(user, installed)
            print(f"[model: {model} - {why}]")
        auto_fix = False
        messages.append({"role": "user", "content": user})
        reply = chat(model, messages)
        messages.append({"role": "assistant", "content": reply})

        files = save_files(reply, project)
        if files:
            print("\nSaved:", *[f"  {f.relative_to(project)}" for f in files], sep="\n")
            open_in_editor(project, files)
            err = try_run(project, files)
            if err:
                same = prev_err is not None and error_key(err) == error_key(prev_err)
                prev_err = err
                user = build_fix_prompt(err, same)
                auto_fix = True
                continue
            prev_err = None  # ran fine (or was skipped): reset the repeat detector
        else:
            print("\n[no files detected - ask the model to use filename= code blocks]")
        user = input("\nRefine (/test to write+run tests, 'exit' to quit)\n> ")


if __name__ == "__main__":
    try:
        main()
    except (EOFError, KeyboardInterrupt):
        print("\nBye.")
```

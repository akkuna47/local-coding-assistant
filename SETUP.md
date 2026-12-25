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
4. It offers to run the program (in any supported language, see below). If it errors, the error goes back to the model to fix.

**Commands at the prompt:**

| Type | Effect |
|---|---|
| Any request | Refines or extends the code |
| `/run` | Runs the current project again (build + run) and feeds any error back to the model |
| `/test` | Writes unit tests, runs them, and lets the model fix failures (up to 3 tries) |
| `/lang <name>` | Force a language (`python`, `javascript`, `typescript`, `powershell`, `go`, `java`, `csharp`, `rust`) or `/lang auto` |
| `exit` | Quit |
| `Ctrl+C` | Cancel |

### Languages it can run and test

The agent detects the language from the files the model writes. Running and testing need that language's toolchain on the PATH. If one is missing it tells you what to install and does not guess.

| Language | Needs | Runs with | Tests with |
|---|---|---|---|
| Python | Python 3 | `python file.py` | pytest, or unittest if pytest is missing |
| JavaScript | Node.js | `node file.js` | `node --test` (built-in `node:test`), files `*.test.js` |
| TypeScript | Node.js 22.6+ (24 recommended) | `node file.ts` (types are stripped; imports need the `.ts` extension; no `enum`/`namespace`) | `node --test`, files `*.test.ts` |
| PowerShell | PowerShell 7 (`pwsh`) | `pwsh -File script.ps1` | Pester 5+, files `*.Tests.ps1` (offers to install Pester if missing) |
| Go | Go | `go run .` (creates `go.mod` if missing) | `go test ./...`, files `*_test.go` |
| Java | JDK (`javac`, `java`) | `javac` then `java` | A plain test class with `main()` that exits 1 on failure (no JUnit needed); uses Maven or Gradle if `pom.xml` / `build.gradle` exists |
| C# (.NET) | .NET SDK | `dotnet run` (creates the `csproj` if missing) | xUnit if a NuGet feed is configured, otherwise a dependency-free console test project in `tests/` |
| Rust | Rust (`cargo`) | `cargo run` (creates `Cargo.toml` if missing) | `cargo test` (`#[test]` functions) |

Notes: first runs of .NET and Rust are slow (restore/compile). xUnit needs internet to download packages the first time; if NuGet has no source (some company laptops), the agent switches to the offline test style automatically and tells you how to add nuget.org if you prefer xUnit. Programs that never exit (web servers) are stopped after 30 seconds.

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
| `[cannot run Go: 'go' is not installed...]` (or Java, Rust, etc.) | Install that language's toolchain (the message gives the link) and reopen PowerShell so the PATH updates |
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

Languages it can write, run and test: Python, JavaScript, TypeScript, PowerShell, Go,
Java, C# (.NET) and Rust. Running/testing needs that language's toolchain installed.
Commands: /run, /test, /lang <name|auto>, /model <name|auto>, exit

How it works:
  1. You describe what you want.
  2. The model replies with code in fenced blocks, each tagged with a filename
     (e.g. ```python filename=app.py).
  3. Files are saved into ./workspace/<project>/ and opened in VS Code.
  4. Optionally runs the program (any supported language) and feeds errors back to the model to self-fix.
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
import time
import urllib.request
from datetime import datetime
from pathlib import Path

# Never crash on characters the console cannot show (test runners print symbols like a check mark).
for _stream in (sys.stdout, sys.stderr):
    try:
        _stream.reconfigure(errors="replace")
    except Exception:
        pass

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
- When asked to fix an error, return the corrected full files.
- Use the standard layout for the language:
  Java: one public class per file, named after the class; the entry class has public static void main.
  Go: package main (go.mod is created for you). Rust: Cargo layout, src/main.rs (Cargo.toml is created for you).
  C#: .NET console app, entry file Program.cs (the csproj is created for you if you omit it).
  JavaScript/TypeScript: run with Node.js. Node runs .ts files directly by stripping types, so in TypeScript
  relative imports MUST include the .ts extension and you must not use enum, namespace or parameter properties.
  PowerShell: a .ps1 script."""

BLOCK = re.compile(r"```[^\n`]*?filename=([^\s`]+)[^\n`]*\n(.*?)```", re.S)


def chat(model, messages):
    req = urllib.request.Request(
        OLLAMA,
        data=json.dumps({"model": model, "messages": messages, "stream": True, "keep_alive": "30m",
                         "options": {"temperature": 0.2, "num_ctx": 16384}}).encode(),
        headers={"Content-Type": "application/json"},
    )
    out = []
    thinking = False
    t0 = time.time()
    stats = ""
    try:
        with urllib.request.urlopen(req) as r:
            for line in r:
                if not line.strip():
                    continue
                obj = json.loads(line)
                if obj.get("done") and obj.get("eval_count") and obj.get("eval_duration"):
                    stats = f", {obj['eval_count'] / (obj['eval_duration'] / 1e9):.1f} tokens/s"
                msg = obj.get("message", {})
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
    except KeyboardInterrupt:  # Ctrl+C stops this reply only; closing the connection stops the model
        print(f"\n[stopped after {time.time() - t0:.1f} s - keeping what was written so far. Press Ctrl+C at the prompt to quit]")
        return "".join(out) or "(stopped before any output)"
    print(f"\n[finished in {time.time() - t0:.1f} s{stats}]")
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


# ---------------------------------------------------------------------------
# Multi-language support: how to run and test each language
# ---------------------------------------------------------------------------
SKIP_DIRS = {".out", "target", "node_modules", "bin", "obj", ".git", "__pycache__", ".venv", "venv"}
MAIN_RE = re.compile(r"static\s+(?:async\s+)?(?:void|int|Task(?:<int>)?)\s+Main\s*\(")
JAVA_MAIN_RE = re.compile(r"public\s+static\s+void\s+main\s*\(")
TEST_MARK = {
    "python": r"def test_|unittest",
    "javascript": r"\b(test|it|describe)\s*\(",
    "typescript": r"\b(test|it|describe)\s*\(",
    "powershell": r"\bIt\s+['\"]",
    "go": r"func\s+Test\w+\s*\(",
    "java": r"static\s+void\s+main",
    "csharp": r"\[(Fact|Theory)|static\s+(?:async\s+)?(?:int|void)\s+Main",
    "rust": r"#\[test\]",
}


class ToolMissing(Exception):
    """The language's toolchain is not installed: nothing the model can fix."""


class PlanError(Exception):
    """Something the model can fix (for example: no test files were written)."""


class Step:
    def __init__(self, cmd, timeout=120):
        self.cmd, self.timeout = cmd, timeout


class Lang:
    def __init__(self, key, name, exts, aliases=()):
        self.key, self.name, self.exts, self.aliases = key, name, tuple(exts), tuple(aliases)


LANGS = {l.key: l for l in [
    Lang("python", "Python", [".py"], ["py"]),
    Lang("javascript", "JavaScript", [".js", ".mjs", ".cjs"], ["js", "node"]),
    Lang("typescript", "TypeScript", [".ts", ".mts", ".cts"], ["ts"]),
    Lang("powershell", "PowerShell", [".ps1"], ["ps1", "ps", "pwsh"]),
    Lang("go", "Go", [".go"], ["golang"]),
    Lang("java", "Java", [".java"], []),
    Lang("csharp", "C# (.NET)", [".cs"], ["c#", "cs", "dotnet", ".net", "net"]),
    Lang("rust", "Rust", [".rs"], ["rs"]),
]}
EXT_LANG = {e: l for l in LANGS.values() for e in l.exts}
NAME_LANG = {"go.mod": "go", "cargo.toml": "rust", "pom.xml": "java"}
INSTALL = {
    "node": "Install Node.js from https://nodejs.org",
    "pwsh": "Install PowerShell from https://aka.ms/powershell",
    "go": "Install Go from https://go.dev/dl",
    "javac": "Install a JDK (for example Temurin from https://adoptium.net)",
    "java": "Install a JDK (for example Temurin from https://adoptium.net)",
    "dotnet": "Install the .NET SDK from https://dotnet.microsoft.com/download",
    "cargo": "Install Rust from https://rustup.rs",
    "mvn": "Install Maven (pom.xml found) from https://maven.apache.org",
    "gradle": "Install Gradle (build.gradle found) from https://gradle.org",
}


def find_lang(text):
    t = text.strip().lower()
    for l in LANGS.values():
        if t == l.key or t in l.aliases:
            return l
    return None


def tool(*alts):
    for a in alts:
        p = shutil.which(a)
        if p:
            return p
    raise ToolMissing(f"'{alts[0]}' is not installed. " + INSTALL.get(alts[0], ""))


def relp(project, f):
    return Path(f).resolve().relative_to(project.resolve()).as_posix()


def project_files(project):
    out = []
    for p in sorted(project.rglob("*")):
        if p.is_file() and not (set(p.relative_to(project).parts[:-1]) & SKIP_DIRS):
            out.append(p)
    return out


def read_text(p):
    try:
        return Path(p).read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""


def is_test(key, rel):
    n = rel.rsplit("/", 1)[-1]
    if key == "python":
        return n.startswith("test_") or n.endswith("_test.py")
    if key in ("javascript", "typescript"):
        return re.search(r"\.(test|spec)\.[cm]?[jt]s$", n) is not None
    if key == "powershell":
        return n.lower().endswith(".tests.ps1")
    if key == "go":
        return n.endswith("_test.go")
    if key == "java":
        return re.search(r"Tests?\.java$", n) is not None
    if key == "csharp":
        return rel.startswith("tests/") or re.search(r"Tests?\.cs$", n) is not None
    if key == "rust":
        return rel.startswith("tests/")
    return False


def lang_of(project, f):
    """Language of a file, or None (test files and .d.ts do not count)."""
    name = Path(f).name
    if name.lower() in NAME_LANG:
        return LANGS[NAME_LANG[name.lower()]]
    if name.endswith(".csproj"):
        return LANGS["csharp"]
    if name.endswith(".d.ts"):
        return None
    return EXT_LANG.get(Path(f).suffix.lower())


def detect_run_lang(project, saved, forced):
    if forced:
        return forced
    for f in saved:
        l = lang_of(project, f)
        if l and not is_test(l.key, relp(project, f)):
            return l
    return None


def detect_project_lang(project, forced):
    if forced:
        return forced
    counts = {}
    for f in project_files(project):
        l = lang_of(project, f)
        if l and f.suffix and not is_test(l.key, relp(project, f)):
            counts[l.key] = counts.get(l.key, 0) + 1
    return LANGS[max(counts, key=counts.get)] if counts else LANGS["python"]


def pick_main(lang, project, saved):
    pool = [f for f in project_files(project) if f.suffix.lower() in lang.exts
            and not f.name.endswith(".d.ts") and not is_test(lang.key, relp(project, f))]
    first = [f for f in pool if f in saved or f.resolve() in {s.resolve() for s in saved}] or pool
    if not first:
        raise PlanError(f"no {lang.name} source file to run")
    pref = ("main", "index", "app", "program", "server")
    first.sort(key=lambda f: (pref.index(f.stem.lower()) if f.stem.lower() in pref else 99, f.name))
    return first[0]


def node_ts_flags(node):
    r = subprocess.run([node, "--version"], capture_output=True, text=True, timeout=15)
    try:
        major, minor = [int(x) for x in r.stdout.strip().lstrip("v").split(".")[:2]]
    except ValueError:
        major, minor = 0, 0
    if major >= 24 or (major == 23 and minor >= 6) or (major == 22 and minor >= 18):
        return []
    if major >= 23 or (major == 22 and minor >= 6):
        return ["--experimental-strip-types"]
    raise ToolMissing("Running TypeScript needs Node.js 22.6 or newer (24 recommended). " + INSTALL["node"])


def ensure_ts_package(project):
    """TypeScript runs as ES modules; a package.json says so (and stops Node searching parent folders)."""
    if not (project / "package.json").exists():
        (project / "package.json").write_text('{\n  "type": "module"\n}\n', encoding="utf-8")


def ps_exe():
    return tool("pwsh", "powershell")


def ps_args(exe, rest):
    pre = ["-NoProfile", "-NonInteractive"]
    if platform.system() == "Windows":
        pre += ["-ExecutionPolicy", "Bypass"]
    return [exe] + pre + rest


def ensure_pester(exe):
    q = subprocess.run([exe, "-NoProfile", "-NonInteractive", "-Command",
                        "$v=(Get-Module -ListAvailable Pester | Sort-Object Version -Descending | "
                        "Select-Object -First 1).Version; if($v){$v.Major}else{0}"],
                       capture_output=True, text=True, timeout=90)
    nums = [l.strip() for l in q.stdout.splitlines() if l.strip().isdigit()]
    if nums and int(nums[-1]) >= 5:
        return
    if input("Pester 5+ is needed to run PowerShell tests. Install it for your user "
             "(Install-Module, needs internet)? [y/N] ").strip().lower() != "y":
        raise ToolMissing("Pester 5+ is required for PowerShell tests (Install-Module Pester -Scope CurrentUser).")
    r = subprocess.run([exe, "-NoProfile", "-NonInteractive", "-Command",
                        "Install-Module Pester -MinimumVersion 5.2 -Scope CurrentUser -Force -SkipPublisherCheck"],
                       capture_output=True, text=True, timeout=300)
    if r.returncode != 0:
        raise ToolMissing("Could not install Pester: " + (r.stdout + r.stderr).strip()[-500:])


def dotnet_tfm(dotnet):
    r = subprocess.run([dotnet, "--version"], capture_output=True, text=True, timeout=30)
    major = (r.stdout.strip().split(".") or ["8"])[0]
    return f"net{major}.0" if major.isdigit() else "net8.0"


def ensure_dotnet_app(project, dotnet):
    """Find (or create) the app .csproj. Returns its path relative to the project."""
    files = project_files(project)
    apps = [p for p in files if p.suffix == ".csproj" and relp(project, p).split("/")[0] != "tests"]
    cs = [p for p in files if p.suffix == ".cs" and relp(project, p).split("/")[0] != "tests"]
    if not apps:
        if not cs:
            raise PlanError("no .cs files to build")
        exe = any(p.name == "Program.cs" or MAIN_RE.search(read_text(p)) for p in cs)
        (project / "app.csproj").write_text(
            '<Project Sdk="Microsoft.NET.Sdk">\n  <PropertyGroup>\n'
            + ('    <OutputType>Exe</OutputType>\n' if exe else '')
            + f'    <TargetFramework>{dotnet_tfm(dotnet)}</TargetFramework>\n'
            '    <ImplicitUsings>enable</ImplicitUsings>\n    <Nullable>enable</Nullable>\n'
            '  </PropertyGroup>\n</Project>\n', encoding="utf-8")
        apps = [project / "app.csproj"]
    app = apps[0]
    text = read_text(app)
    if 'Remove="tests' not in text and "</Project>" in text:  # keep test sources out of the app build
        app.write_text(text.replace("</Project>", '  <ItemGroup>\n    <Compile Remove="tests/**" />\n  </ItemGroup>\n</Project>'),
                       encoding="utf-8")
    return relp(project, app)


def csharp_mode(dotnet):
    """'xunit' when a NuGet feed other than the offline cache is configured, else 'plain'
    (dependency-free console tests that work with no internet)."""
    forced = os.environ.get("CODER_CSHARP_TESTS", "").lower()
    if forced in ("xunit", "plain"):
        return forced
    try:
        r = subprocess.run([dotnet, "nuget", "list", "source"], capture_output=True, text=True, timeout=60)
    except Exception:
        return "plain"
    for line in r.stdout.splitlines():
        if "[Enabled]" in line and "offline packages" not in line.lower():
            return "xunit"
    return "plain"


def ensure_dotnet_tests(project, dotnet, app_rel, mode):
    tdir = project / "tests"
    existing = [p for p in tdir.glob("*.csproj")] if tdir.is_dir() else []
    if existing:
        return relp(project, existing[0])
    tdir.mkdir(exist_ok=True)
    head = ('<Project Sdk="Microsoft.NET.Sdk">\n  <PropertyGroup>\n'
            + ('' if mode == "xunit" else '    <OutputType>Exe</OutputType>\n')
            + f'    <TargetFramework>{dotnet_tfm(dotnet)}</TargetFramework>\n'
            '    <ImplicitUsings>enable</ImplicitUsings>\n    <Nullable>enable</Nullable>\n'
            + ('    <IsPackable>false</IsPackable>\n' if mode == "xunit" else '')
            + '  </PropertyGroup>\n')
    pkgs = ('  <ItemGroup>\n'
            '    <PackageReference Include="Microsoft.NET.Test.Sdk" Version="*" />\n'
            '    <PackageReference Include="xunit" Version="*" />\n'
            '    <PackageReference Include="xunit.runner.visualstudio" Version="*" />\n'
            '  </ItemGroup>\n') if mode == "xunit" else ''
    (tdir / "Tests.csproj").write_text(
        head + pkgs + f'  <ItemGroup>\n    <ProjectReference Include="../{app_rel}" />\n  </ItemGroup>\n</Project>\n',
        encoding="utf-8")
    return "tests/Tests.csproj"


def ensure_cargo(project):
    if (project / "Cargo.toml").exists():
        return
    rs = [p for p in project_files(project) if p.suffix == ".rs"]
    if not rs:
        raise PlanError("no .rs files to build")
    toml = '[package]\nname = "app"\nversion = "0.1.0"\nedition = "2021"\n'
    if (project / "src/main.rs").exists() or (project / "src/lib.rs").exists():
        pass
    elif (project / "main.rs").exists():
        toml += '\n[[bin]]\nname = "app"\npath = "main.rs"\n'
    elif (project / "lib.rs").exists():
        toml += '\n[lib]\npath = "lib.rs"\n'
    else:
        main = next((p for p in rs if "fn main" in read_text(p)), None)
        if main:
            toml += f'\n[[bin]]\nname = "app"\npath = "{relp(project, main)}"\n'
        else:
            toml += f'\n[lib]\npath = "{relp(project, rs[0])}"\n'
    (project / "Cargo.toml").write_text(toml, encoding="utf-8")


def java_mains(project):
    out = []
    for f in project_files(project):
        if f.suffix == ".java":
            t = read_text(f)
            if JAVA_MAIN_RE.search(t):
                pkg = re.search(r"^\s*package\s+([\w.]+)\s*;", t, re.M)
                out.append(((pkg.group(1) + "." if pkg else "") + f.stem, f))
    return out


def java_compile(project):
    javac = tool("javac")
    srcs = [relp(project, f) for f in project_files(project) if f.suffix == ".java"]
    if not srcs:
        raise PlanError("no .java files to compile")
    shutil.rmtree(project / ".out", ignore_errors=True)
    return Step([javac, "-d", ".out"] + srcs, 180)


def have_pytest():
    return subprocess.run([sys.executable, "-c", "import pytest"],
                          capture_output=True).returncode == 0


def run_plan(lang, project, saved):
    """Steps that build (if needed) and run the program. May raise ToolMissing / PlanError."""
    k = lang.key
    if k == "python":
        return [Step([sys.executable, relp(project, pick_main(lang, project, saved))], 30)]
    if k == "javascript":
        return [Step([tool("node"), relp(project, pick_main(lang, project, saved))], 30)]
    if k == "typescript":
        node = tool("node")
        flags = node_ts_flags(node)
        ensure_ts_package(project)
        return [Step([node] + flags + [relp(project, pick_main(lang, project, saved))], 30)]
    if k == "powershell":
        return [Step(ps_args(ps_exe(), ["-File", relp(project, pick_main(lang, project, saved))]), 30)]
    if k == "go":
        go = tool("go")
        steps = [] if (project / "go.mod").exists() else [Step([go, "mod", "init", "app"], 60)]
        return steps + [Step([go, "run", "."], 90)]
    if k == "java":
        java = tool("java")
        compile_step = java_compile(project)
        mains = [(c, f) for c, f in java_mains(project) if not is_test("java", relp(project, f))]
        if not mains:
            raise PlanError("no Java class with public static void main(String[] args) was found")
        mains.sort(key=lambda m: (m[0].rsplit(".", 1)[-1] != "Main", m[0]))
        return [compile_step, Step([java, "-cp", ".out", mains[0][0]], 30)]
    if k == "csharp":
        dotnet = tool("dotnet")
        return [Step([dotnet, "run", "--project", ensure_dotnet_app(project, dotnet), "--nologo"], 240)]
    if k == "rust":
        cargo = tool("cargo")
        ensure_cargo(project)
        return [Step([cargo, "run", "--quiet"], 240)]
    raise PlanError(f"running {lang.name} is not supported")


def has_tests(lang, project):
    files = project_files(project)
    if lang.key == "rust":
        cands = [f for f in files if f.suffix == ".rs"]
    else:
        cands = [f for f in files if f.suffix.lower() in lang.exts or f.suffix == ".cs"
                 if is_test(lang.key, relp(project, f))]
    return any(re.search(TEST_MARK[lang.key], read_text(f)) for f in cands)


def test_plan(lang, project):
    """Steps that run the tests. May raise ToolMissing / PlanError."""
    k = lang.key
    if k == "python":
        has = have_pytest()
        if not has:
            print("[pytest not installed - using unittest. Optional: pip install pytest]")
        cmd = ([sys.executable, "-m", "pytest", "-q", "--tb=short"] if has
               else [sys.executable, "-m", "unittest", "discover", "-v"])
        return [Step(cmd, 120)]
    if k in ("javascript", "typescript"):
        node = tool("node")
        flags = node_ts_flags(node) if k == "typescript" else []
        if k == "typescript":
            ensure_ts_package(project)
        tests = [relp(project, f) for f in project_files(project)
                 if f.suffix.lower() in lang.exts and is_test(k, relp(project, f))]
        if not tests or not has_tests(lang, project):
            ext = "ts" if k == "typescript" else "js"
            raise PlanError(f"No tests were found. Save tests as <name>.test.{ext} using node:test (test(...) calls).")
        return [Step([node] + flags + ["--test"] + tests, 120)]
    if k == "powershell":
        exe = ps_exe()
        if not has_tests(lang, project):
            raise PlanError("No Pester tests were found. Save tests as <Name>.Tests.ps1 using Describe/It.")
        ensure_pester(exe)
        script = ("Import-Module Pester -MinimumVersion 5.2; $c = New-PesterConfiguration; "
                  "$c.Run.Path = '.'; $c.Run.Exit = $true; $c.Output.Verbosity = 'Normal'; "
                  "Invoke-Pester -Configuration $c")
        return [Step(ps_args(exe, ["-Command", script]), 180)]
    if k == "go":
        go = tool("go")
        if not has_tests(lang, project):
            raise PlanError("No Go tests were found. Save tests as <name>_test.go with func TestXxx(t *testing.T).")
        steps = [] if (project / "go.mod").exists() else [Step([go, "mod", "init", "app"], 60)]
        return steps + [Step([go, "test", "./..."], 240)]
    if k == "java":
        if (project / "pom.xml").exists():
            return [Step([tool("mvn"), "-q", "-B", "test"], 600)]
        if (project / "build.gradle").exists() or (project / "build.gradle.kts").exists():
            return [Step([tool("gradle"), "test", "--console=plain", "-q"], 600)]
        java = tool("java")
        compile_step = java_compile(project)
        classes = [c for c, f in java_mains(project) if is_test("java", relp(project, f))]
        if not classes:
            raise PlanError("No Java test class with a main() method was found. Name it <Something>Test.java.")
        return [compile_step] + [Step([java, "-cp", ".out", c], 60) for c in classes]
    if k == "csharp":
        dotnet = tool("dotnet")
        if not has_tests(lang, project):
            raise PlanError("No C# tests were found. Put the tests in files under a tests/ folder.")
        app = ensure_dotnet_app(project, dotnet)
        mode = csharp_mode(dotnet)
        tests = ensure_dotnet_tests(project, dotnet, app, mode)
        if mode == "xunit":
            return [Step([dotnet, "test", tests, "--nologo"], 600)]
        return [Step([dotnet, "run", "--project", tests, "--nologo"], 300)]
    if k == "rust":
        cargo = tool("cargo")
        if not has_tests(lang, project):
            raise PlanError("No Rust tests were found. Add #[test] functions inside a #[cfg(test)] mod tests.")
        ensure_cargo(project)
        return [Step([cargo, "test", "-q"], 600)]
    raise PlanError(f"testing {lang.name} is not supported")


def exec_steps(project, steps, timeout_is_error):
    """Run steps in order. Returns (True|False|None, output); None means timed out and that is not an error."""
    env = dict(os.environ, PYTHONIOENCODING="utf-8", NO_COLOR="1", DOTNET_NOLOGO="1",
               DOTNET_CLI_TELEMETRY_OPTOUT="1", CARGO_TERM_COLOR="never")
    log = []
    for st in steps:
        shown = [Path(st.cmd[0]).name] + st.cmd[1:]
        print("$ " + subprocess.list2cmdline(shown))
        try:
            r = subprocess.run(st.cmd, cwd=project, capture_output=True, text=True, encoding="utf-8",
                               errors="replace", timeout=st.timeout, stdin=subprocess.DEVNULL, env=env)
        except subprocess.TimeoutExpired:
            msg = f"[timed out after {st.timeout}s]"
            print(msg)
            return (False if timeout_is_error else None), msg
        out = (r.stdout + r.stderr).strip()
        if out:
            print(out)
        log.append(out)
        if r.returncode != 0:
            return False, "\n".join(x for x in log if x)[-4000:]
    return True, "\n".join(x for x in log if x)[-4000:]


def try_run(project, files, forced=None, ask=True):
    """Build and run the program. Returns (error_text_or_None, language_or_None)."""
    lang = detect_run_lang(project, files, forced)
    if lang is None:
        return None, None
    try:
        steps = run_plan(lang, project, files)
    except ToolMissing as e:
        print(f"[cannot run {lang.name}: {e}]")
        return None, lang
    except PlanError as e:
        print(f"[{e}]")
        return None, lang
    if ask and input(f"Run it as {lang.name}? [y/N] ").strip().lower() != "y":
        return None, lang
    ok, out = exec_steps(project, steps, timeout_is_error=False)
    if ok is None:
        return None, lang
    if ok:
        print("[ran OK]")
        return None, lang
    return out, lang


TEST_PROMPT = ("Write unit tests for the {lang} code files above. {hint} Save the tests as filename= code "
               "blocks (full file contents). Cover normal cases, edge cases and errors. "
               "Import from the existing modules; do not redefine the code under test.")
FIX_PROMPT = ("These tests failed. Decide whether the bug is in the CODE or the TEST. "
              "Prefer fixing the code; only change a test if it is genuinely wrong. NEVER weaken, "
              "delete or skip tests just to make them pass. Return full corrected files.\n\n{out}")
MAX_FIX_ROUNDS = 3


def csharp_test_hint():
    if csharp_mode(tool("dotnet")) == "xunit":
        return ("Use xUnit ([Fact] / [Theory] with Assert). Put test files in a tests/ folder (for example "
                "tests/CalculatorTests.cs). Do NOT write a csproj; one is created for you.")
    return ("Do NOT use xUnit or NUnit (NuGet packages cannot be downloaded here). Put the tests in a file under "
            "a tests/ folder (for example tests/Tests.cs): a static class with an explicit "
            "public static int Main() that runs the checks, prints every failure, and returns 1 if any check "
            "failed, else 0. Do NOT write a csproj; one is created for you.")


def test_hint(lang):
    k = lang.key
    if k == "python":
        fw = ("pytest" if have_pytest() else
              "the standard-library unittest module ONLY (pytest is NOT installed; never import pytest)")
        return f"Use {fw}. Name the files test_*.py."
    return {
        "javascript": "Use Node's built-in test runner: import test from 'node:test' and assert from "
                      "'node:assert/strict' (or require them). Match the module style (require vs import) of the "
                      "source files. Name test files <name>.test.js.",
        "typescript": "Use Node's built-in test runner (node:test and node:assert/strict). Name test files "
                      "<name>.test.ts. Node runs TypeScript by stripping types, so relative imports MUST include "
                      "the .ts extension (import { add } from './math.ts') and do not use enum, namespace or "
                      "constructor parameter properties.",
        "powershell": "Use Pester 5 syntax (Describe / It / Should -Be). Dot-source the script under test inside "
                      "BeforeAll using $PSScriptRoot. Name test files <Name>.Tests.ps1.",
        "go": "Use the standard testing package, table-driven where sensible. Name files <name>_test.go in the "
              "same package as the code under test.",
        "java": "Do NOT use JUnit (no build tool is available). Write a plain class named <Something>Test with "
                "public static void main(String[] args) that runs the checks, prints every failure, and calls "
                "System.exit(1) if any check failed (exit normally when all pass).",
        "csharp": csharp_test_hint(),
        "rust": "Add a #[cfg(test)] mod tests with #[test] functions at the bottom of the relevant source file(s) "
                "and return the FULL updated source file(s) (or use tests/*.rs if src/lib.rs exists).",
    }[k]


def run_tests(project, lang=None):
    """Returns (passed, output). Raises ToolMissing for a missing toolchain."""
    lang = lang or detect_project_lang(project, None)
    try:
        steps = test_plan(lang, project)
    except PlanError as e:
        return False, str(e)
    ok, out = exec_steps(project, steps, timeout_is_error=True)
    if not ok and lang.key == "csharp" and re.search(r"\bNU1[0-9]{3}\b", out):
        raise ToolMissing("NuGet could not restore packages (no working package source or no internet). "
                          "Add nuget.org with: dotnet nuget add source https://api.nuget.org/v3/index.json -n nuget.org "
                          "(or your company's NuGet feed), then run again.")
    return bool(ok), out[-4000:]


def test_cycle(model, messages, project, forced=None):
    """Generate tests, run them, and let the model fix failures (max rounds)."""
    lang = detect_project_lang(project, forced)
    print(f"[language: {lang.name}]")
    try:
        hint = test_hint(lang)
    except ToolMissing as e:
        print(f"[cannot test {lang.name}: {e}]")
        return
    messages.append({"role": "user", "content": TEST_PROMPT.format(lang=lang.name, hint=hint)})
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
        try:
            passed, out = run_tests(project, lang)
        except ToolMissing as e:
            print(f"\n[cannot run {lang.name} tests: {e}]")
            return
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
    if "is public, should be declared in a file named" in low:
        hints.append("In Java a public class must live in a file with exactly the same name (Foo -> Foo.java).")
    if "err_unsupported_typescript_syntax" in low or "err_unknown_file_extension" in low:
        hints.append("Node runs TypeScript by only stripping types: do not use enum, namespace or constructor "
                     "parameter properties, and relative imports must include the .ts extension.")
    if "err_module_not_found" in low or "cannot find module" in low:
        hints.append("In ES modules a relative import needs the file extension (./math.js or ./math.ts).")
    if "xunit" in low and ("cs0246" in low or "could not be found" in low):
        hints.append("xUnit test files must be under the tests/ folder (tests/*.cs); do not write a csproj.")
    if "declared and not used" in low or "imported and not used" in low:
        hints.append("Go refuses unused variables and imports: remove them or use them.")
    return hints


_VERSIONS = {}


def tool_version(lang):
    if lang.key == "python":
        return platform.python_version()
    cmd = {"javascript": ["node", "--version"], "typescript": ["node", "--version"],
           "powershell": ["pwsh", "--version"], "go": ["go", "version"], "java": ["java", "-version"],
           "csharp": ["dotnet", "--version"], "rust": ["rustc", "--version"]}[lang.key]
    if lang.key not in _VERSIONS:
        try:
            r = subprocess.run(cmd, capture_output=True, text=True, timeout=20)
            _VERSIONS[lang.key] = ((r.stdout + r.stderr).strip().splitlines() or [""])[0]
        except Exception:
            _VERSIONS[lang.key] = ""
    return _VERSIONS[lang.key]


def build_fix_prompt(err, repeated, lang=None):
    lang = lang or LANGS["python"]
    ver = tool_version(lang)
    parts = [f"Running the program failed. Environment: {platform.system()} {platform.release()}, "
             f"{lang.name}{' ' + ver if ver else ''}.", f"Error output:\n{err}"]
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
          "Languages: Python, JavaScript, TypeScript, PowerShell, Go, Java, C#, Rust\n"
          "Commands: /run, /test, /lang <name|auto>, /model <name|auto>, exit\n")

    messages = [{"role": "system", "content": SYSTEM}]
    user = args.task or input("What should I build?\n> ")
    auto_fix = False
    prev_err = None
    forced_lang = None
    while user.strip().lower() not in ("exit", "quit", ""):
        low = user.strip().lower()
        if low.startswith("/model"):
            arg = user.strip()[6:].strip()
            forced = None if arg in ("", "auto") else arg
            print(f"[mode: {'forced -> ' + forced if forced else 'auto'}]")
            user = input("> ")
            continue
        if low.startswith("/lang"):
            arg = user.strip()[5:].strip()
            if arg in ("", "auto"):
                forced_lang = None
            elif find_lang(arg):
                forced_lang = find_lang(arg)
            else:
                print("[unknown language. Use: " + ", ".join(LANGS) + ", or auto]")
            print(f"[language: {forced_lang.name if forced_lang else 'auto-detect'}]")
            user = input("> ")
            continue
        if low == "/run":
            err, run_lang = try_run(project, project_files(project), forced_lang, ask=False)
            if err:
                same = prev_err is not None and error_key(err) == error_key(prev_err)
                prev_err = err
                user = build_fix_prompt(err, same, run_lang)
                auto_fix = True
                continue
            prev_err = None
            user = input("\nRefine (/run, /test, 'exit' to quit)\n> ")
            continue
        if low == "/test":
            test_cycle(model, messages, project, forced_lang)
            user = input("\nRefine (/run, /test, 'exit' to quit)\n> ")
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
            err, run_lang = try_run(project, files, forced_lang)
            if err:
                same = prev_err is not None and error_key(err) == error_key(prev_err)
                prev_err = err
                user = build_fix_prompt(err, same, run_lang)
                auto_fix = True
                continue
            prev_err = None  # ran fine (or was skipped): reset the repeat detector
        else:
            print("\n[no files detected - ask the model to use filename= code blocks]")
        user = input("\nRefine (/run, /test, 'exit' to quit)\n> ")


if __name__ == "__main__":
    try:
        main()
    except (EOFError, KeyboardInterrupt):
        print("\nBye.")
```

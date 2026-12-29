# Codex Token Shield

**Languages:** [Português](README.md) · **English**

A portable kit of configurations, subagents, profiles, and fail-open hooks designed to reduce token waste in **Codex CLI** without sacrificing planning or code-review quality.

## What this kit addresses

- **Oversized terminal outputs:** unbounded commands (e.g., dumping whole files with `Get-Content` / `cat` or running verbose test suites) can burn thousands of tokens in one shot. `tool_output_token_limit` + the `codex_token_guard.py` hook + `skeleton.py` block blind reads of files >200 lines and guide surgical reads.
- **Late compaction:** default auto-compaction usually waits until the context window is nearly full. This kit compacts earlier (`80000` tokens by default/build and `60000` in `plan`/`review`) with a lean `compact_prompt` that keeps only the goal, changed files, decisions, and open errors.
- **No preventive hook (*fail-open*):** `hooks.json` enables `PreToolUse`, `SubagentStop`, and `PreCompact`. If any internal error or invalid JSON occurs, the hook exits `0` (*fail-open*) so it never blocks your session.
- **No profiles or subagent ladder:** separates planning/review (`plan`, `review`), routine execution (`build`), and 7 specialized subagents (`leitor_leve` → `executor_extra`) so heavy models are not wasted on simple searches.

---

## Disclaimer and expectations

> **Read before applying:** this repository is shared **"as is"**, purely as a reference and starting point.
>
> - **No warranties / no liability:** the author **is not responsible** for any issues, broken configurations, context loss, unexpected behavior, or changes caused to your environment, projects, or Codex CLI installation. Review the files and keep backups before applying any change.
> - **Not a promise to eliminate 100% of token usage:** these improvements help cut obvious waste and enforce good habits, but **they do not guarantee fixed savings or solve 100% of token consumption**.
> - **Results vary across many variables:** real-world impact depends on the platform/Codex CLI version, the models used, your subscription plan, project size and type, enabled plugins/MCPs, file sizes, and how you run each session, among other factors.

---

## How to install

### Option 1: Self-adapting installer via `PROMPT.md` (Recommended)
1. Clone or download this repository.
2. Open [PROMPT.md](PROMPT.md), adjust `<URL_OU_CAMINHO_DO_REPO>` if needed, and paste it into Codex.
3. Codex itself will diagnose your system, create `.bak` backups, adapt model names for your account, non-destructively merge `config.toml`, and run final validation checks.

*(Note: `PROMPT.md` is currently written in Portuguese; Codex understands and executes it cleanly regardless of your system language.)*

### Option 2: Installer script + manual merge

**Windows (PowerShell):**
```powershell
.\install.ps1
```

**macOS / Linux:**
```bash
chmod +x install.sh
./install.sh
```

The scripts:
- Respect `$env:CODEX_HOME` / `$CODEX_HOME` (default: `~/.codex`).
- Create `.bak` backups (or `.bak.<timestamp>` if a `.bak` already exists) before replacing any existing file.
- **Do not overwrite your `config.toml`:** after running the script, manually merge the keys from [config.snippet.toml](config.snippet.toml) into the top of your `~/.codex/config.toml`.

---

## Daily usage

```bash
# Surgical planning (shorter window, high reasoning)
codex --profile plan

# Cost-effective routine execution
codex --profile build

# Final diff-focused review
codex --profile review
```

To inspect the structure of a large file before reading specific line ranges:
```bash
python ~/.codex/scripts/skeleton.py path/to/file.py
# (on Linux/macOS, use python3 if preferred)
```

---

## Note on model names

The files inside `agents/` and `profiles/` use this kit's default model names (`gpt-6-luna`, `gpt-6.2-sol`, `gpt-6.3-astra`).  
If your plan or account uses different model identifiers, update the `model` field in the `.toml` files under `~/.codex/agents/` and `~/.codex/*.config.toml` (or use Option 1 with `PROMPT.md` to adapt them automatically).

---

## How each file works

A concise breakdown of **what each file is**, **why it exists**, **how it works**, and **what result it brings**:

### 1. `config.snippet.toml`
- **What it is:** a short snippet of config keys to merge into the top of your `~/.codex/config.toml`.
- **Why it exists:** default Codex behavior allows very large tool outputs and only compacts history once the context window is nearly saturated.
- **How it works:** sets a per-output cap (`tool_output_token_limit = 6000`), lowers auto-compaction (`model_auto_compact_token_limit = 80000`), and replaces `compact_prompt` with a concise summary template. It also includes guidance to disable non-coding plugins and enable lazy worker mode in `node_repl` (if used).
- **Expected result:** lower risk of a single tool output blowing up context and leaner windows over long sessions.

### 2. `AGENTS.md`
- **What it is:** the global instruction file read by Codex at `~/.codex/AGENTS.md`.
- **Why it exists:** without concrete rules, models tend to perform large reads on the main thread, loop on the same error, and blur reading vs. execution.
- **How it works:** defines numeric limits (40–60 lines per command, run `skeleton.py` before reading files >200 lines, subagent summaries ≤25 lines), a *fail-fast* rule (after 2 identical failures, escalate with only the minimal diagnosis), and the exact list of available subagents.
- **Expected result:** more consistent delegation and less raw output dumped into the main thread.

### 3. `hooks.json`
- **What it is:** the native Codex CLI hook registration template (uses `__PYTHON__` and `__CODEX_HOME__` placeholders filled during installation).
- **Why it exists:** text instructions (`AGENTS.md`) rely on model compliance; hooks run **outside the LLM** and add a deterministic safeguard layer.
- **How it works:** connects `PreToolUse` (before shell commands), `SubagentStop` (when a subagent finishes), and `PreCompact` (before compaction) to `codex_token_guard.py`.
- **Expected result:** automatic interception of unbounded reads/verbose commands and local auditing of compaction and subagent events.

### 4. `scripts/codex_token_guard.py`
- **What it is:** a lightweight, *fail-open* Python script executed by the hooks.
- **Why it exists:** to turn token-saving rules into practical checks without ever blocking your workflow on unexpected payloads.
- **How it works:**
  - On `PreToolUse`, allows already-filtered commands (`-TotalCount`, `Select-Object`, `skeleton.py`, `head`, `tail`, `pytest -q`, etc.), blocks (`exit 2`) unbounded reads (`Get-Content` / `type` / `cat`) on files over 200 lines while pointing to `skeleton.py`, and prints a lightweight hint (`systemMessage`) on verbose commands (`pytest`, `npm test`, unfiltered `git diff`).
  - On `SubagentStop` and `PreCompact`, logs only the timestamp and payload size to `$CODEX_HOME/tmp/`.
  - On invalid JSON or any internal exception, exits `0` (*fail-open*).
- **Expected result:** fewer accidental full-file dumps in history and basic visibility into compaction and subagent sizes.

### 5. `scripts/skeleton.py`
- **What it is:** a zero-dependency Python structural code extractor bundled inside the repo.
- **Why it exists:** reading an entire 300–1000 line file just to locate one function wastes far more tokens than necessary.
- **How it works:** uses Python's native AST for `.py` files and regex patterns for TypeScript/JavaScript, Go, Rust, C#, Java, and SQL, returning only signatures (classes, functions, methods, routes) with exact line ranges (`[L10-L45]`).
- **Expected result:** lets the model map large files for a fraction of the tokens, then read only the exact line range needed.

### 6. `agents/*.toml` (7 subagents)
- **What it is:** individual subagent profiles installed in `~/.codex/agents/`.
- **Why it exists:** to avoid paying heavy-model reasoning cost for both trivial lookups and complex architectural bugs.
- **How it works:** establishes a clear ladder:
  - **Read-only:** `leitor_leve` (`low`), `leitor` (`medium`), `leitor_alto` (`high`).
  - **Execution:** `executor_leve` (`low`), `executor_medio` (`medium`), `executor` (`high`).
  - **Final escalation:** `executor_extra` (`high`) — only after persistent failures or critical ambiguity.
- **Expected result:** better cost-to-effort routing across task types.

### 7. `profiles/*.config.toml` (`plan`, `build`, `review`)
- **What it is:** 3 standalone profile files installed at the root of `~/.codex/` and activated via `codex --profile <name>`.
- **Why it exists:** to separate phases that benefit from heavy reasoning from routine implementation loops.
- **How it works:**
  - `plan.config.toml`: focused on planning with tighter output cap (`4000`) and earlier compaction (`60000`).
  - `build.config.toml`: focused on cost-effective execution (`6000` / `80000`).
  - `review.config.toml`: focused on final diff review (`6000` / `60000`).
- **Expected result:** stronger heavy-model quality where it matters most (planning and reviewing) without carrying that overhead across the whole session.

### 8. `PROMPT.md`
- **What it is:** a self-adapting setup prompt ready to paste into Codex.
- **Why it exists:** every user has a different OS, Codex version, available model list, and `config.toml` — blindly copying files breaks things.
- **How it works:** instructs Codex to diagnose the local environment, create `.bak` backups, adapt model names, non-destructively merge `config.toml`, render `hooks.json`, and run validation checks.
- **Expected result:** guided installation with lower risk of conflicting with your existing setup.

### 9. `install.ps1` and `install.sh`
- **What it is:** local installation scripts for Windows (PowerShell) and macOS/Linux (Bash).
- **Why it exists:** for users who prefer running an explicit script instead of having the agent copy files.
- **How it works:** respects `$CODEX_HOME` (default `~/.codex`), creates `.bak` backups (timestamped if one already exists), copies `AGENTS.md`, `agents/`, `profiles/`, and `scripts/`, renders `hooks.json` with real machine paths, and **does not overwrite** your existing `config.toml`.
- **Expected result:** repeatable, transparent, and reversible installation.

---

## Repository structure

```text
codex-token-shield/
├── AGENTS.md                   # Delegation rules, output limits, and subagent ladder
├── PROMPT.md                   # Self-adapting setup prompt for Codex
├── README.md                   # Main documentation (Portuguese)
├── README.en.md                # Documentation (English)
├── LICENSE                     # MIT License
├── .gitignore                  # Ignores backups, Python caches, and temp files
├── config.snippet.toml         # Optimization keys to merge into config.toml
├── hooks.json                  # Hook template (PreToolUse, SubagentStop, PreCompact)
├── install.ps1                 # Windows installer (PowerShell)
├── install.sh                  # macOS/Linux installer (Bash)
├── agents/                     # 7 subagent profiles (.toml)
│   ├── leitor_leve.toml
│   ├── leitor.toml
│   ├── leitor_alto.toml
│   ├── executor_leve.toml
│   ├── executor_medio.toml
│   ├── executor.toml
│   └── executor_extra.toml
├── profiles/                   # 3 standalone profiles (.config.toml)
│   ├── plan.config.toml
│   ├── build.config.toml
│   └── review.config.toml
└── scripts/
    ├── codex_token_guard.py    # Fail-open hook + local metrics in $CODEX_HOME/tmp
    └── skeleton.py             # AST/regex code structure extractor
```

---

## Security and rollback

- **Zero telemetry / zero network calls:** no script sends data off your machine; local `subagent-stop` and `pre-compact` metrics stay strictly inside `$CODEX_HOME/tmp/`.
- **Fail-open:** on any unexpected payload or exception, `codex_token_guard.py` exits with code `0` so it never blocks your workflow.
- **`.bak` backups:** every pre-existing file touched during installation gets a `.bak` backup (without overwriting older backups). To roll back, restore the matching `.bak` files and remove the newly added files under `~/.codex/agents/`, `~/.codex/scripts/`, and `~/.codex/*.config.toml`.

#!/usr/bin/env python3
"""Lightweight portable fail-open token-guard hook for Codex CLI."""

from __future__ import annotations

import json
import os
import re
import shlex
import sys
from datetime import datetime, timezone
from pathlib import Path

CODEX_HOME = Path(os.environ.get("CODEX_HOME") or (Path.home() / ".codex"))
SCRIPTS_DIR = Path(__file__).resolve().parent
SKELETON_PATH = SCRIPTS_DIR / "skeleton.py"
TMP_DIR = CODEX_HOME / "tmp"
METRICS_FILE = TMP_DIR / "token_guard_metrics.jsonl"
COMPACT_LOG = TMP_DIR / "last_compact.log"
PYTHON_HINT = sys.executable or ("python" if os.name == "nt" else "python3")

ALLOW_MARKERS = (
    "skeleton.py",
    "Select-Object",
    "Measure-Object",
    "Select-String",
    "-TotalCount",
    "-First",
    "-Last",
    "-Tail",
    "head ",
    "tail ",
    "sed -n",
    "git diff --stat",
    "git status",
    "git log -n",
    "pytest -q",
    "npm test --silent",
)

READ_CMD_RE = re.compile(
    r"(?:^|[;&]\s*)(?:Get-Content|type|cat)\s+(.+)$",
    re.IGNORECASE,
)


def _extract_command(payload: dict) -> str:
    tool_input = payload.get("tool_input")
    if isinstance(tool_input, dict):
        cmd = tool_input.get("command") or tool_input.get("cmd")
        if isinstance(cmd, str):
            return cmd
    cmd = payload.get("command")
    return cmd if isinstance(cmd, str) else ""


def _resolve_candidate_paths(args_str: str, cwd: str | None) -> list[Path]:
    try:
        tokens = shlex.split(args_str, posix=(os.name != "nt"))
    except ValueError:
        tokens = args_str.split()

    base = Path(cwd) if cwd and os.path.isdir(cwd) else Path.cwd()
    paths: list[Path] = []
    for raw_tok in tokens:
        tok = raw_tok.strip().strip('"').strip("'")
        if not tok or tok.startswith("-"):
            continue
        p = Path(tok)
        if not p.is_absolute():
            p = base / p
        if p.is_file():
            paths.append(p)
    return paths


def _count_lines_over(path: Path, threshold: int = 200) -> int | None:
    try:
        with path.open("r", encoding="utf-8", errors="ignore") as f:
            for idx, _ in enumerate(f, 1):
                if idx > threshold:
                    return idx
    except OSError:
        return None
    return None


def _is_verbose_command(cmd: str) -> bool:
    low = cmd.lower()
    if re.search(r"\bpytest\b", low) and "-q" not in low:
        return True
    if re.search(r"\bnpm\s+test\b", low) and "--silent" not in low:
        return True
    if re.search(r"\bgit\s+diff\b", low) and "--stat" not in low and not re.search(r"(?:^|\s)-u\d*(?:\s|$)", low):
        return True
    return False


def handle_pre_tool(payload: dict) -> int:
    cmd = _extract_command(payload).strip()
    if not cmd:
        return 0

    cmd_low = cmd.lower()
    if any(marker.lower() in cmd_low for marker in ALLOW_MARKERS):
        return 0

    has_pipe = "|" in cmd
    has_limit = "-totalcount" in cmd_low or "-tail" in cmd_low
    if not has_pipe and not has_limit:
        match = READ_CMD_RE.search(cmd)
        if match:
            cwd = payload.get("cwd") if isinstance(payload.get("cwd"), str) else None
            for path in _resolve_candidate_paths(match.group(1), cwd):
                if _count_lines_over(path, 200) is not None:
                    sys.stderr.write(
                        f'Bloqueio Token-Guard: "{path}" tem >200 linhas. '
                        f'Use `{PYTHON_HINT} "{SKELETON_PATH}" "{path}"` ou filtro de linhas '
                        f'(ex.: -TotalCount 60, Select-Object -First 60, head -n 60, sed -n "1,60p").\n'
                    )
                    return 2

    if _is_verbose_command(cmd):
        sys.stdout.write(
            json.dumps(
                {
                    "systemMessage": "Dica Token-Guard: adicione filtro de saída (ex.: -q, --silent, --stat, Select-Object -First 40)."
                },
                ensure_ascii=False,
            )
            + "\n"
        )
    return 0


def handle_subagent_stop(raw: str) -> int:
    TMP_DIR.mkdir(parents=True, exist_ok=True)
    entry = {
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "event": "subagent-stop",
        "chars": len(raw),
    }
    with METRICS_FILE.open("a", encoding="utf-8") as f:
        f.write(json.dumps(entry, ensure_ascii=False) + "\n")
    return 0


def handle_pre_compact(raw: str) -> int:
    TMP_DIR.mkdir(parents=True, exist_ok=True)
    ts = datetime.now(timezone.utc).isoformat()
    with COMPACT_LOG.open("a", encoding="utf-8") as f:
        f.write(f"{ts} pre-compact chars={len(raw)}\n")
    return 0


def main() -> int:
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    raw = sys.stdin.read()
    try:
        payload = json.loads(raw) if raw.strip() else {}
    except Exception:
        return 0

    if not isinstance(payload, dict):
        return 0

    if mode == "pre-tool":
        return handle_pre_tool(payload)
    if mode == "subagent-stop":
        return handle_subagent_stop(raw)
    if mode == "pre-compact":
        return handle_pre_compact(raw)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception:
        sys.exit(0)

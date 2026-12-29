#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}"
CODEX_HOME="${CODEX_HOME%/}"

backup_if_exists() {
  local target="$1"
  if [ -e "$target" ]; then
    local bak="${target}.bak"
    if [ -e "$bak" ]; then
      bak="${target}.bak.$(date +%Y%m%d-%H%M%S)"
    fi
    cp -p "$target" "$bak"
    echo "[backup] $target -> $bak"
  fi
}

resolve_python() {
  if command -v python3 >/dev/null 2>&1; then
    echo "python3"
  elif command -v python >/dev/null 2>&1; then
    echo "python"
  else
    echo ""
  fi
}

echo "=== Codex Token Shield Installer (macOS/Linux) ==="
echo "CODEX_HOME: $CODEX_HOME"

AGENTS_DIR="$CODEX_HOME/agents"
SCRIPTS_DIR="$CODEX_HOME/scripts"

mkdir -p "$CODEX_HOME" "$AGENTS_DIR" "$SCRIPTS_DIR"

# Backup preventivo de config.toml caso exista (este script NAO altera config.toml)
CONFIG_TOML="$CODEX_HOME/config.toml"
backup_if_exists "$CONFIG_TOML"

# 1. AGENTS.md
TARGET_AGENTS_MD="$CODEX_HOME/AGENTS.md"
backup_if_exists "$TARGET_AGENTS_MD"
cp "$REPO_DIR/AGENTS.md" "$TARGET_AGENTS_MD"
echo "[ok] AGENTS.md -> $TARGET_AGENTS_MD"

# 2. Subagentes (agents/*.toml -> $CODEX_HOME/agents/)
for f in "$REPO_DIR"/agents/*.toml; do
  name="$(basename "$f")"
  dest="$AGENTS_DIR/$name"
  backup_if_exists "$dest"
  cp "$f" "$dest"
  echo "[ok] agents/$name -> $dest"
done

# 3. Perfis standalone (profiles/*.config.toml -> raiz de $CODEX_HOME)
for f in "$REPO_DIR"/profiles/*.config.toml; do
  name="$(basename "$f")"
  dest="$CODEX_HOME/$name"
  backup_if_exists "$dest"
  cp "$f" "$dest"
  echo "[ok] profiles/$name -> $dest"
done

# 4. Scripts (scripts/*.py -> $CODEX_HOME/scripts/)
for f in "$REPO_DIR"/scripts/*.py; do
  name="$(basename "$f")"
  dest="$SCRIPTS_DIR/$name"
  backup_if_exists "$dest"
  cp "$f" "$dest"
  chmod +x "$dest"
  echo "[ok] scripts/$name -> $dest"
done

# 5. Renderiza hooks.json
PYTHON_BIN="$(resolve_python)"
HOOK_PYTHON="${PYTHON_BIN:-python3}"
TARGET_HOOKS="$CODEX_HOME/hooks.json"
backup_if_exists "$TARGET_HOOKS"

TEMPLATE_CONTENT="$(cat "$REPO_DIR/hooks.json")"
RENDERED_HOOKS="${TEMPLATE_CONTENT//__PYTHON__/$HOOK_PYTHON}"
RENDERED_HOOKS="${RENDERED_HOOKS//__CODEX_HOME__/$CODEX_HOME}"
printf '%s\n' "$RENDERED_HOOKS" > "$TARGET_HOOKS"
echo "[ok] hooks.json renderizado -> $TARGET_HOOKS"

# 6. Validacao Python de sintaxe JSON, TOML e scripts
if [ -n "$PYTHON_BIN" ]; then
  echo ""
  echo "Validando arquivos instalados..."
  "$PYTHON_BIN" - "$CODEX_HOME" <<'PY'
import json
import pathlib
import py_compile
import sys

codex_home = pathlib.Path(sys.argv[1])
with (codex_home / "hooks.json").open("r", encoding="utf-8") as f:
    json.load(f)
print("[valid] hooks.json: JSON ok")

for pyf in sorted((codex_home / "scripts").glob("*.py")):
    py_compile.compile(str(pyf), doraise=True)
    print(f"[valid] {pyf.name}: Python syntax ok")

try:
    import tomllib
except ImportError:
    tomllib = None

if tomllib is not None:
    toml_files = list(codex_home.glob("*.config.toml")) + list((codex_home / "agents").glob("*.toml"))
    for tf in sorted(toml_files):
        with tf.open("rb") as f:
            tomllib.load(f)
        print(f"[valid] {tf.relative_to(codex_home)}: TOML ok")
else:
    print("[warn] Python < 3.11 detectado; validacao TOML ignorada (tomllib indisponivel).")
PY
else
  echo "[warn] python3/python nao encontrado no PATH. Instale Python 3 para rodar os hooks e scripts."
fi

echo ""
echo "=== Proximo passo obrigatorio ==="
echo "Este script NAO sobrescreve seu config.toml."
echo "Mescle manualmente as chaves de '$REPO_DIR/config.snippet.toml' no topo de '$CONFIG_TOML'"
echo "ou cole o conteudo de '$REPO_DIR/PROMPT.md' no Codex para mesclar de forma automatica e nao-destrutiva."

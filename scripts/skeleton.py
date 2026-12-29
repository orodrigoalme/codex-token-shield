#!/usr/bin/env python3
"""
Universal Code Skeleton Extractor (Codex Token Shield)
Extrai a estrutura de arquivos de código (classes, funções, métodos, rotas e linhas exatas)
consumindo ~95% menos tokens do que ler o arquivo inteiro.
Suporta: Python (AST nativo), TypeScript/JavaScript, Go, Rust, C#, Java, SQL.
"""
import ast
import os
import re
import sys

# Garante saída UTF-8 no Windows
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")


def extract_python_skeleton(source: str, filepath: str) -> str:
    """Usa o módulo AST nativo para mapear classes, funções, decoradores e docstrings curtas."""
    try:
        tree = ast.parse(source, filename=filepath)
    except SyntaxError as e:
        return f"⚠️ Erro de sintaxe Python em {filepath}: {e}\n" + extract_regex_skeleton(source, ".py")

    lines_out = []
    total_lines = len(source.splitlines())
    lines_out.append(f"📄 {os.path.basename(filepath)} ({total_lines} linhas) [Python AST]")

    for node in tree.body:
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            lines_out.append(_format_py_func(node, indent="  "))
        elif isinstance(node, ast.ClassDef):
            end_ln = getattr(node, "end_lineno", node.lineno)
            bases = [ast.unparse(b) for b in node.bases] if hasattr(ast, "unparse") else []
            base_str = f"({', '.join(bases)})" if bases else ""
            doc = ast.get_docstring(node)
            doc_str = f' — "{doc.splitlines()[0].strip()[:80]}"' if doc else ""
            lines_out.append(f"  [L{node.lineno}-L{end_ln}] class {node.name}{base_str}{doc_str}")
            for item in node.body:
                if isinstance(item, (ast.FunctionDef, ast.AsyncFunctionDef)):
                    lines_out.append(_format_py_func(item, indent="    "))
        elif isinstance(node, ast.Assign):
            # Captura constantes globais em UPPER_CASE
            targets = [t.id for t in node.targets if isinstance(t, ast.Name) and t.id.isupper()]
            if targets:
                lines_out.append(f"  [L{node.lineno}] const {', '.join(targets)}")

    return "\n".join(lines_out)


def _format_py_func(node, indent: str = "  ") -> str:
    prefix = "async def" if isinstance(node, ast.AsyncFunctionDef) else "def"
    end_ln = getattr(node, "end_lineno", node.lineno)
    args_list = [a.arg for a in node.args.args]
    if len(args_list) > 5:
        args_str = ", ".join(args_list[:5]) + ", ..."
    else:
        args_str = ", ".join(args_list)

    decos = []
    for d in node.decorator_list:
        if hasattr(ast, "unparse"):
            decos.append(f"@{ast.unparse(d)}")
    deco_prefix = (" ".join(decos) + " ") if decos else ""

    doc = ast.get_docstring(node)
    doc_str = f' — "{doc.splitlines()[0].strip()[:75]}"' if doc else ""
    return f"{indent}[L{node.lineno}-L{end_ln}] {deco_prefix}{prefix} {node.name}({args_str}){doc_str}"


PATTERNS_BY_EXT = {
    ".ts": [
        re.compile(r"^\s*(export\s+)?(default\s+)?(async\s+)?(function|class|interface|type|enum)\s+([A-Za-z0-9_]+)"),
        re.compile(r"^\s*(export\s+)?const\s+([A-Za-z0-9_]+)\s*=\s*(async\s*)?(\([^)]*\)|[A-Za-z0-9_]+)\s*=>"),
        re.compile(r"^\s*(public|private|protected|async)\s+([A-Za-z0-9_]+)\s*\([^;]*\)\s*\{"),
    ],
    ".go": [
        re.compile(r"^\s*func\s+(\([^)]+\)\s*)?([A-Za-z0-9_]+)\s*\("),
        re.compile(r"^\s*type\s+([A-Za-z0-9_]+)\s+(struct|interface)"),
    ],
    ".rs": [
        re.compile(r"^\s*(pub(\([^)]+\))?\s+)?(async\s+)?fn\s+([A-Za-z0-9_]+)"),
        re.compile(r"^\s*(pub(\([^)]+\))?\s+)?(struct|enum|trait|impl)\s+([A-Za-z0-9_<>]+)"),
    ],
    ".sql": [
        re.compile(r"^\s*CREATE\s+(OR\s+REPLACE\s+)?(TABLE|FUNCTION|PROCEDURE|VIEW|INDEX|TRIGGER)\s+([^\s(]+)", re.IGNORECASE),
    ],
}


def extract_regex_skeleton(source: str, ext: str) -> str:
    lines = source.splitlines()
    out = [f"📄 ({len(lines)} linhas) [{ext}]"]
    group_ext = ".ts" if ext in (".ts", ".tsx", ".js", ".jsx", ".cs", ".java") else ext
    patterns = PATTERNS_BY_EXT.get(group_ext, PATTERNS_BY_EXT[".ts"])

    for idx, line in enumerate(lines, start=1):
        stripped = line.strip()
        if not stripped or stripped.startswith(("//", "#", "/*", "*")):
            continue
        for pat in patterns:
            if pat.search(line):
                clean = stripped[:100].rstrip("{")
                out.append(f"  [L{idx}] {clean}")
                break
    return "\n".join(out)


def inspect_path(target_path: str) -> str:
    if not os.path.exists(target_path):
        return f"❌ Caminho não encontrado: {target_path}"

    if os.path.isdir(target_path):
        results = []
        ignore_dirs = {".git", ".venv", "venv", "node_modules", "__pycache__", "dist", "build", ".next"}
        for root, dirs, files in os.walk(target_path):
            dirs[:] = [d for d in dirs if d not in ignore_dirs]
            for f in sorted(files):
                ext = os.path.splitext(f)[1].lower()
                if ext in (".py", ".ts", ".tsx", ".js", ".jsx", ".go", ".rs", ".sql", ".cs", ".java"):
                    full = os.path.join(root, f)
                    results.append(inspect_file(full))
        return "\n\n".join(results) if results else "Nenhum arquivo de código suportado encontrado."

    return inspect_file(target_path)


def inspect_file(filepath: str) -> str:
    ext = os.path.splitext(filepath)[1].lower()
    try:
        with open(filepath, "r", encoding="utf-8", errors="replace") as f:
            source = f.read()
    except Exception as e:
        return f"❌ Erro ao ler {filepath}: {e}"

    if ext == ".py":
        return extract_python_skeleton(source, filepath)
    return f"📄 {os.path.basename(filepath)} " + extract_regex_skeleton(source, ext)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Uso: python skeleton.py <caminho_arquivo_ou_pasta>")
        sys.exit(1)
    for arg in sys.argv[1:]:
        print(inspect_path(arg))

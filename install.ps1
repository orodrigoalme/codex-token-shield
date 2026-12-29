#Requires -Version 5.1
<#
.SYNOPSIS
    Instalador portatil do Codex Token Shield para Windows.
.DESCRIPTION
    Copia AGENTS.md, perfis, subagentes e scripts para $env:CODEX_HOME (padrao: ~/.codex),
    renderiza hooks.json com caminhos reais e valida JSON/TOML/Python sem sobrescrever config.toml.
#>

$ErrorActionPreference = "Stop"

$RepoDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$CodexHome = if ($env:CODEX_HOME -and $env:CODEX_HOME.Trim() -ne "") {
    $env:CODEX_HOME.Trim()
} else {
    Join-Path $HOME ".codex"
}

function Backup-FileIfExists {
    param([Parameter(Mandatory = $true)][string]$TargetPath)
    if (Test-Path -LiteralPath $TargetPath) {
        $bakPath = "$TargetPath.bak"
        if (Test-Path -LiteralPath $bakPath) {
            $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
            $bakPath = "$TargetPath.bak.$stamp"
        }
        Copy-Item -LiteralPath $TargetPath -Destination $bakPath -Force
        Write-Host "[backup] $TargetPath -> $bakPath"
    }
}

function Resolve-PythonCommand {
    foreach ($candidate in @("python", "python3")) {
        $cmd = Get-Command $candidate -ErrorAction SilentlyContinue
        if ($cmd) {
            return @{
                Exec = $candidate
                HookToken = $candidate
            }
        }
    }
    $pyLauncher = Get-Command "py" -ErrorAction SilentlyContinue
    if ($pyLauncher) {
        $exePath = (& py -3 -c "import sys; print(sys.executable)" 2>$null)
        if ($LASTEXITCODE -eq 0 -and $exePath) {
            $norm = ($exePath.Trim() -replace "\\", "/")
            $hookTok = if ($norm -match "\s") { '\"' + $norm + '\"' } else { $norm }
            return @{
                Exec = $exePath.Trim()
                HookToken = $hookTok
            }
        }
    }
    return @{
        Exec = $null
        HookToken = "python"
    }
}

Write-Host "=== Codex Token Shield Installer (Windows) ==="
Write-Host "CODEX_HOME: $CodexHome"

$AgentsDir = Join-Path $CodexHome "agents"
$ScriptsDir = Join-Path $CodexHome "scripts"

New-Item -ItemType Directory -Path $CodexHome -Force | Out-Null
New-Item -ItemType Directory -Path $AgentsDir -Force | Out-Null
New-Item -ItemType Directory -Path $ScriptsDir -Force | Out-Null

# Backup preventivo do config.toml caso exista (este script NAO altera config.toml)
$ConfigTomlPath = Join-Path $CodexHome "config.toml"
Backup-FileIfExists -TargetPath $ConfigTomlPath

# 1. AGENTS.md
$TargetAgentsMd = Join-Path $CodexHome "AGENTS.md"
Backup-FileIfExists -TargetPath $TargetAgentsMd
Copy-Item -LiteralPath (Join-Path $RepoDir "AGENTS.md") -Destination $TargetAgentsMd -Force
Write-Host "[ok] AGENTS.md -> $TargetAgentsMd"

# 2. Subagentes (agents/*.toml -> $CODEX_HOME/agents/)
Get-ChildItem -Path (Join-Path $RepoDir "agents") -Filter "*.toml" | ForEach-Object {
    $dest = Join-Path $AgentsDir $_.Name
    Backup-FileIfExists -TargetPath $dest
    Copy-Item -LiteralPath $_.FullName -Destination $dest -Force
    Write-Host "[ok] agents/$($_.Name) -> $dest"
}

# 3. Perfis standalone (profiles/*.config.toml -> raiz de $CODEX_HOME)
Get-ChildItem -Path (Join-Path $RepoDir "profiles") -Filter "*.config.toml" | ForEach-Object {
    $dest = Join-Path $CodexHome $_.Name
    Backup-FileIfExists -TargetPath $dest
    Copy-Item -LiteralPath $_.FullName -Destination $dest -Force
    Write-Host "[ok] profiles/$($_.Name) -> $dest"
}

# 4. Scripts (scripts/*.py -> $CODEX_HOME/scripts/)
Get-ChildItem -Path (Join-Path $RepoDir "scripts") -Filter "*.py" | ForEach-Object {
    $dest = Join-Path $ScriptsDir $_.Name
    Backup-FileIfExists -TargetPath $dest
    Copy-Item -LiteralPath $_.FullName -Destination $dest -Force
    Write-Host "[ok] scripts/$($_.Name) -> $dest"
}

# 5. Renderiza hooks.json com barras '/' para evitar problemas de escape no JSON
$PyInfo = Resolve-PythonCommand
$CodexHomePosix = ($CodexHome -replace "\\", "/").TrimEnd("/")
$HooksTemplate = Get-Content -LiteralPath (Join-Path $RepoDir "hooks.json") -Raw -Encoding UTF8
$RenderedHooks = $HooksTemplate.Replace("__PYTHON__", $PyInfo.HookToken).Replace("__CODEX_HOME__", $CodexHomePosix)

$TargetHooks = Join-Path $CodexHome "hooks.json"
Backup-FileIfExists -TargetPath $TargetHooks
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($TargetHooks, $RenderedHooks, $Utf8NoBom)
Write-Host "[ok] hooks.json renderizado -> $TargetHooks"

# 6. Validacao Python de sintaxe JSON, TOML e scripts
if ($PyInfo.Exec) {
    Write-Host "`nValidando arquivos instalados..."
    $ValidatePy = @'
import json, pathlib, py_compile, sys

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
'@
    $ValidatePy | & $PyInfo.Exec - $CodexHome
    if ($LASTEXITCODE -ne 0) {
        throw "Falha na validacao dos arquivos instalados."
    }
} else {
    Write-Warning "Python nao encontrado no PATH. Instale Python 3 para rodar os hooks e scripts."
}

Write-Host "`n=== Proximo passo obrigatorio ==="
Write-Host "Este script NAO sobrescreve seu config.toml."
Write-Host "Mescle manualmente as chaves de '$RepoDir\config.snippet.toml' no topo de '$ConfigTomlPath'"
Write-Host "ou cole o conteudo de '$RepoDir\PROMPT.md' no Codex para mesclar de forma automatica e nao-destrutiva."

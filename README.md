# Codex Token Shield

Kit portátil de configuração, subagentes, perfis e hooks para reduzir o desperdício de tokens no **Codex CLI** sem comprometer a qualidade de planejamento e revisão.

## O que este kit resolve

- **Outputs gigantes no terminal:** comandos sem limite (ex.: ler arquivos inteiros com `Get-Content` / `cat` ou rodar testes verbosos) consomem milhares de tokens de uma vez. O `tool_output_token_limit` + hook `codex_token_guard.py` + `skeleton.py` bloqueiam leituras cegas de arquivos >200 linhas e orientam leituras cirúrgicas.
- **Compactação tardia:** o padrão de compactação automática costuma esperar o contexto ficar saturado. O kit antecipa a compactação (`80000` tokens no padrão/build e `60000` em `plan`/`review`) com um `compact_prompt` enxuto que preserva apenas objetivo, arquivos alterados, decisões e erros abertos.
- **Falta de hook preventivo (*fail-open*):** `hooks.json` ativa `PreToolUse`, `SubagentStop` e `PreCompact`. Se ocorrer qualquer erro interno ou JSON inválido, o hook retorna `0` (*fail-open*) para nunca travar sua sessão.
- **Falta de perfis e escada de subagentes:** separa planejamento/revisão (`plan`, `review`), execução rotineira (`build`) e 7 subagentes especializados (`leitor_leve` → `executor_extra`) para evitar gastar modelo pesado em buscas simples.

---

## Como instalar

### Opção 1: Instalador Auto-Adaptativo via `PROMPT.md` (Recomendado)
1. Clone ou baixe este repositório.
2. Abra o conteúdo de [PROMPT.md](PROMPT.md), ajuste `<URL_OU_CAMINHO_DO_REPO>` se necessário e cole no Codex.
3. O próprio Codex fará diagnóstico do seu sistema, backups `.bak`, adaptação dos modelos da sua conta, merge não-destrutivo do `config.toml` e validação final.

### Opção 2: Script de instalação + merge manual

**Windows (PowerShell):**
```powershell
.\install.ps1
```

**macOS / Linux:**
```bash
chmod +x install.sh
./install.sh
```

Os scripts:
- Respeitam `$env:CODEX_HOME` / `$CODEX_HOME` (padrão: `~/.codex`).
- Criam backups `.bak` (ou `.bak.<timestamp>` se já houver `.bak`) antes de substituir qualquer arquivo existente.
- **Não sobrescrevem seu `config.toml`:** após rodar o script, mescle manualmente as chaves de [config.snippet.toml](config.snippet.toml) no topo do seu `~/.codex/config.toml`.

---

## Como usar no dia a dia

```bash
# Planejamento cirúrgico (janela mais curta, raciocínio alto)
codex --profile plan

# Execução rotineira econômica
codex --profile build

# Revisão final focada em diff
codex --profile review
```

Para mapear a estrutura de um arquivo grande antes de ler trechos específicos:
```bash
python ~/.codex/scripts/skeleton.py caminho/do/arquivo.py
# (no Linux/macOS, use python3 se preferir)
```

---

## Aviso sobre nomes de modelos

Os arquivos em `agents/` e `profiles/` usam os nomes de modelo padrão deste kit (`gpt-6-luna`, `gpt-6.2-sol`, `gpt-6.3-astra`).  
Se o seu plano ou conta utilizar outros identificadores de modelo, ajuste o campo `model` nos arquivos `.toml` em `~/.codex/agents/` e `~/.codex/*.config.toml` (ou use a Opção 1 com `PROMPT.md` para adaptar automaticamente).

---

## Estrutura do repositório

```text
codex-token-shield/
├── AGENTS.md                   # Regras de delegação, limites de saída e escada de subagentes
├── PROMPT.md                   # Prompt auto-adaptativo para instalação assistida pelo Codex
├── README.md                   # Documentação principal
├── LICENSE                     # Licença MIT
├── .gitignore                  # Ignora backups, caches Python e temporários
├── config.snippet.toml         # Chaves de otimização para mesclar no config.toml
├── hooks.json                  # Template de hooks (PreToolUse, SubagentStop, PreCompact)
├── install.ps1                 # Instalador para Windows (PowerShell)
├── install.sh                  # Instalador para macOS/Linux
├── agents/                     # 7 perfis de subagentes (.toml)
│   ├── leitor_leve.toml
│   ├── leitor.toml
│   ├── leitor_alto.toml
│   ├── executor_leve.toml
│   ├── executor_medio.toml
│   ├── executor.toml
│   └── executor_extra.toml
├── profiles/                   # 3 perfis standalone (.config.toml)
│   ├── plan.config.toml
│   ├── build.config.toml
│   └── review.config.toml
└── scripts/
    ├── codex_token_guard.py    # Hook fail-open + registro de métricas em $CODEX_HOME/tmp
    └── skeleton.py             # Extrator AST/regex de estrutura de código
```

---

## Segurança e rollback

- **Zero telemetria / zero rede:** nenhum script envia dados para fora da sua máquina; métricas locais de `subagent-stop` e `pre-compact` ficam apenas em `$CODEX_HOME/tmp/`.
- **Fail-open:** em qualquer payload inesperado ou exceção, `codex_token_guard.py` encerra com código `0` para não bloquear o fluxo de trabalho.
- **Backups `.bak`:** todos os arquivos pré-existentes tocados na instalação recebem backup `.bak` (sem sobrescrever backups antigos). Para reverter, restaure os arquivos `.bak` correspondentes para os nomes originais e remova os novos arquivos em `~/.codex/agents/`, `~/.codex/scripts/` e `~/.codex/*.config.toml`.

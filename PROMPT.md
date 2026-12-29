# Prompt Instalador Auto-Adaptativo — Codex Token Shield

Copie e cole o bloco abaixo diretamente no **Codex CLI** (ou Codex App) para que ele faça o diagnóstico do seu ambiente, crie backups seguros, adapte os nomes de modelos à sua conta, mescle seu `config.toml` sem destruir nada e valide tudo no final.

> **Dica:** Se você ainda não clonou este repositório localmente, substitua `<URL_OU_CAMINHO_DO_REPO>` pela URL do repositório Git ou pelo caminho da pasta local onde você baixou o `codex-token-shield`.

---

```text
Instale e adapte o kit "Codex Token Shield" neste computador seguindo exatamente as etapas abaixo, sem sobrescrever configurações pessoais existentes sem backup prévio.

Fonte do kit: <URL_OU_CAMINHO_DO_REPO>
(Se for uma URL, clone em uma pasta temporária; se eu estiver rodando dentro da pasta do repositório, use o diretório atual.)

### Etapa 1 — Diagnóstico do Ambiente
1. Identifique o sistema operacional (Windows, macOS ou Linux) e o diretório `CODEX_HOME` (use `$env:CODEX_HOME` / `$CODEX_HOME` se definido; caso contrário `~/.codex`).
2. Verifique as versões e recursos instalados executando:
   - `codex --version`
   - `codex features list`
   - `python --version` ou `python3 --version`
3. Descubra quais modelos estão disponíveis na minha conta/CLI (inspecionando `~/.codex/models_cache.json`, se existir, ou `config.toml` atual).
4. Liste quais plugins estão ativos em `config.toml` (`[plugins.*]`) e se existe configuração para `[mcp_servers.node_repl]`.

### Etapa 2 — Backup Seguro (Obrigatório antes de qualquer edição)
Antes de alterar qualquer arquivo em `CODEX_HOME`, crie backup `.bak` (ou `.bak.<timestamp>` se já existir um `.bak`, nunca sobrescrevendo backups anteriores) para:
- `config.toml`
- `AGENTS.md`
- `hooks.json`
- Qualquer arquivo já existente em `agents/*.toml`, `*.config.toml` ou `scripts/*.py` que será atualizado.

### Etapa 3 — Perguntas Curtas Antes de Modificar Plugins ou Modelos
1. **Plugins não-coding:** Mostre os plugins atualmente habilitados no meu `config.toml` (ex.: `browser`, `computer-use`, `pdf`, `spreadsheets`, `presentations`) e me pergunte quais deles eu quero desabilitar (`enabled = false`) para economizar tokens de ferramentas no contexto inicial. Só altere `[plugins.*]` após minha resposta.
2. **Modelos:** Compare os modelos padrão do kit (`gpt-6-luna`, `gpt-6.2-sol`, `gpt-6.3-astra`) com os modelos disponíveis na minha conta:
   - Se esses modelos estiverem disponíveis, mantenha-os.
   - Se minha conta usar outros slugs de modelo, proponha o mapeamento equivalente (leve / médio / alto) e peça confirmação rápida antes de gravar.

### Etapa 4 — Merge Não-Destrutivo do `config.toml`
Mescle as otimizações de `config.snippet.toml` no meu `CODEX_HOME/config.toml` preservando 100% dos meus projetos (`[projects.*]`), servidores MCP (`[mcp_servers.*]`), autenticação e preferências pessoais:
- No escopo raiz (topo do `config.toml`, antes da primeira seção `[...]`):
  - `tool_output_token_limit = 6000`
  - `model_auto_compact_token_limit = 80000`
  - `compact_prompt` enxuto conforme `config.snippet.toml`
- Se `[mcp_servers.node_repl.env]` existir no meu `config.toml`, ajuste `NODE_REPL_LAZY_TRUSTED_WORKER = "1"`.
- Se `codex features list` indicar que hooks ou multi-agente dependem de alguma feature flag na minha versão do Codex CLI, me avise e habilite apenas com minha confirmação.

### Etapa 5 — Instalação dos Arquivos e Renderização de `hooks.json`
1. Instale `AGENTS.md` em `CODEX_HOME/AGENTS.md` (adaptado com os nomes de modelo confirmados na Etapa 3).
2. Instale os 7 subagentes (`agents/*.toml`) em `CODEX_HOME/agents/` (com os modelos adaptados, se necessário).
3. Instale os 3 perfis (`profiles/*.config.toml`) na raiz de `CODEX_HOME/` (`plan.config.toml`, `build.config.toml`, `review.config.toml`).
4. Copie `scripts/skeleton.py` e `scripts/codex_token_guard.py` para `CODEX_HOME/scripts/`.
5. Renderize `hooks.json` em `CODEX_HOME/hooks.json` substituindo `__PYTHON__` pelo executável Python real da máquina e `__CODEX_HOME__` pelo caminho real de `CODEX_HOME` (use barras `/` no JSON e UTF-8 sem BOM).

### Etapa 6 — Validação Completa
Execute e confirme todas as verificações abaixo antes de concluir:
1. Sintaxe TOML (`tomllib`) em `config.toml`, `*.config.toml` e `agents/*.toml`.
2. Sintaxe JSON (`json.load`) em `hooks.json`.
3. Sintaxe Python (`py_compile`) em `scripts/skeleton.py` e `scripts/codex_token_guard.py`.
4. Teste rápido do hook `codex_token_guard.py pre-tool` com payload sintético (validando que JSON inválido retorna código 0 / *fail-open*).
5. Teste rápido de `codex --profile plan --help` (ou validação equivalente da CLI sem iniciar sessão interativa longa).

### Etapa 7 — Resumo Final e Rollback
Ao terminar, apresente um resumo curto contendo:
- Arquivos criados/atualizados e backups gerados.
- Modelos configurados em cada perfil e subagente.
- Como testar no dia a dia (`codex --profile plan`, `codex --profile build`, `codex --profile review`).
- Comandos exatos para reverter tudo usando os arquivos `.bak`.
```

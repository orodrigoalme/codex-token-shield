# Codex Token Shield

**Idiomas:** **Português** · [English](README.en.md)

Kit portátil de configuração, subagentes, perfis e hooks para reduzir o desperdício de tokens no **Codex CLI** sem comprometer a qualidade de planejamento e revisão.

## O que este kit resolve

- **Outputs gigantes no terminal:** comandos sem limite (ex.: ler arquivos inteiros com `Get-Content` / `cat` ou rodar testes verbosos) consomem milhares de tokens de uma vez. O `tool_output_token_limit` + hook `codex_token_guard.py` + `skeleton.py` bloqueiam leituras cegas de arquivos >200 linhas e orientam leituras cirúrgicas.
- **Compactação tardia:** o padrão de compactação automática costuma esperar o contexto ficar saturado. O kit antecipa a compactação (`80000` tokens no padrão/build e `60000` em `plan`/`review`) com um `compact_prompt` enxuto que preserva apenas objetivo, arquivos alterados, decisões e erros abertos.
- **Falta de hook preventivo (*fail-open*):** `hooks.json` ativa `PreToolUse`, `SubagentStop` e `PreCompact`. Se ocorrer qualquer erro interno ou JSON inválido, o hook retorna `0` (*fail-open*) para nunca travar sua sessão.
- **Falta de perfis e escada de subagentes:** separa planejamento/revisão (`plan`, `review`), execução rotineira (`build`) e 7 subagentes especializados (`leitor_leve` → `executor_extra`) para evitar gastar modelo pesado em buscas simples.

---

## Aviso de responsabilidade e expectativas

> **Leia antes de aplicar:** este repositório é compartilhado **"no estado em que se encontra" (as is)**, apenas como referência e ponto de partida.
>
> - **Sem garantias / sem responsabilização:** o autor **não se responsabiliza** por eventuais problemas, quebras de configuração, perda de contexto, comportamentos inesperados ou alterações causadas no seu ambiente, projetos ou instalação do Codex CLI. Faça revisão do conteúdo e mantenha seus backups antes de aplicar qualquer mudança.
> - **Não é promessa de eliminar 100% do consumo:** estas melhorias ajudam a reduzir desperdícios óbvios e impor boas práticas, mas **não garantem economia fixa nem resolvem 100% do uso de tokens**.
> - **Resultados variam conforme diferentes variáveis:** o impacto real depende da própria plataforma/versão do Codex CLI, dos modelos utilizados, do tamanho e tipo do projeto, da quantidade de plugins/MCPs ativos, do plano assinado, do tamanho dos arquivos e da forma como você conduz cada sessão, entre outros.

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

## Como cada arquivo funciona

Explicação direta sobre **o que é**, **por que existe**, **como funciona** e **qual resultado traz** cada peça do kit:

### 1. `config.snippet.toml`
- **O que é:** um trecho curto com chaves de configuração para mesclar no topo do seu `~/.codex/config.toml`.
- **Por que existe:** porque o comportamento padrão do Codex permite saídas muito grandes de ferramentas e só compacta o histórico quando a janela já está quase cheia.
- **Como funciona:** define um teto por saída (`tool_output_token_limit = 6000`), antecipa a compactação (`model_auto_compact_token_limit = 80000`) e substitui o prompt de compactação (`compact_prompt`) por um resumo objetivo. Também orienta a desligar plugins não usados em código e ativar lazy worker no `node_repl` (se presente).
- **Resultado esperado:** menos risco de uma única saída estourar o contexto e janelas menores ao longo de sessões longas.

### 2. `AGENTS.md`
- **O que é:** o arquivo global de instruções lido pelo Codex em `~/.codex/AGENTS.md`.
- **Por que existe:** sem regras objetivas, o modelo tende a executar leituras grandes na thread principal, repetir tentativas do mesmo erro e ignorar a separação entre leitura e execução.
- **Como funciona:** define limites numéricos (40–60 linhas por comando, `skeleton.py` antes de ler arquivos >200 linhas, resumos de subagentes ≤25 linhas), regra de *fail-fast* (após 2 falhas, escalar passando só o diagnóstico mínimo) e a lista exata de subagentes disponíveis.
- **Resultado esperado:** delegação mais consistente e menor despejo de texto bruto na conversa principal.

### 3. `hooks.json`
- **O que é:** o arquivo de registro de hooks nativos do Codex CLI (template com placeholders `__PYTHON__` e `__CODEX_HOME__`, preenchidos na instalação).
- **Por que existe:** instruções em texto (`AGENTS.md`) dependem da disciplina do modelo; hooks rodam **fora do LLM** e adicionam uma camada real de proteção.
- **Como funciona:** conecta os eventos `PreToolUse` (antes de executar comandos de shell), `SubagentStop` (ao encerrar um subagente) e `PreCompact` (antes de compactar o contexto) ao script `codex_token_guard.py`.
- **Resultado esperado:** interceptação automática de comandos verbosos/leituras inteiras e auditoria local de compactações e retornos de subagentes.

### 4. `scripts/codex_token_guard.py`
- **O que é:** um script Python leve e *fail-open* executado pelos hooks.
- **Por que existe:** para transformar as regras de economia em verificação prática sem travar seu trabalho caso algo inesperado aconteça.
- **Como funciona:**
  - No `PreToolUse`, libera comandos já filtrados (`-TotalCount`, `Select-Object`, `skeleton.py`, `head`, `tail`, `pytest -q`, etc.), bloqueia (`exit 2`) leituras irrestritas (`Get-Content` / `type` / `cat`) em arquivos com mais de 200 linhas indicando o uso de `skeleton.py`, e emite dica (`systemMessage`) em comandos verbosos (`pytest`, `npm test`, `git diff` sem filtro).
  - No `SubagentStop` e `PreCompact`, grava apenas timestamp e tamanho do payload em `$CODEX_HOME/tmp/`.
  - Em qualquer JSON inválido ou exceção interna, retorna `exit 0` (*fail-open*).
- **Resultado esperado:** redução de dumps acidentais de arquivos grandes no histórico e visibilidade básica sobre eventos de compactação e subagentes.

### 5. `scripts/skeleton.py`
- **O que é:** um extrator estrutural de código em Python (embutido no repositório, sem dependências externas).
- **Por que existe:** ler um arquivo inteiro de 300–1000 linhas só para encontrar onde fica uma função gasta muito mais tokens do que o necessário.
- **Como funciona:** usa AST nativo para Python e expressões regulares para TypeScript/JavaScript, Go, Rust, C#, Java e SQL, retornando apenas assinaturas (classes, funções, métodos, rotas) com os números de linha exatos (`[L10-L45]`).
- **Resultado esperado:** permite ao modelo mapear arquivos grandes gastando uma fração dos tokens e depois ler somente o trecho exato necessário.

### 6. `agents/*.toml` (7 subagentes)
- **O que é:** perfis individuais de subagentes instalados em `~/.codex/agents/`.
- **Por que existe:** para evitar usar o mesmo modelo e esforço alto tanto em buscas simples quanto em problemas arquiteturais complexos.
- **Como funciona:** cria uma escada clara:
  - **Consulta:** `leitor_leve` (`low`), `leitor` (`medium`), `leitor_alto` (`high`) — somente leitura, sem editar arquivos.
  - **Execução:** `executor_leve` (`low`), `executor_medio` (`medium`), `executor` (`high`).
  - **Escalonamento final:** `executor_extra` (`high`) — apenas após falhas persistentes ou ambiguidade crítica.
- **Resultado esperado:** melhor distribuição de custo e esforço por tipo de tarefa.

### 7. `profiles/*.config.toml` (`plan`, `build`, `review`)
- **O que é:** 3 arquivos de perfil standalone instalados na raiz de `~/.codex/` e ativados com `codex --profile <nome>`.
- **Por que existe:** para separar os momentos em que vale usar modelo pesado/raciocínio alto dos momentos de execução rotineira.
- **Como funciona:**
  - `plan.config.toml`: foco em planejamento com saída limitada (`4000`) e compactação curta (`60000`).
  - `build.config.toml`: foco em implementação econômica (`6000` / `80000`).
  - `review.config.toml`: foco em revisão final de diff (`6000` / `60000`).
- **Resultado esperado:** mais qualidade do modelo pesado onde ele faz diferença (planejar e revisar) sem carregar esse custo no loop inteiro.

### 8. `PROMPT.md`
- **O que é:** um prompt auto-adaptativo pronto para colar no próprio Codex.
- **Por que existe:** cada pessoa tem um sistema operacional, versão do Codex, modelos disponíveis e `config.toml` diferente — copiar arquivos às cegas facilmente causa erro.
- **Como funciona:** instrui o Codex a diagnosticar o ambiente local, criar backups `.bak`, perguntar/adaptar os nomes de modelo, fazer merge não-destrutivo do `config.toml`, renderizar `hooks.json` e validar tudo no final.
- **Resultado esperado:** instalação assistida com menor risco de conflito na sua configuração atual.

### 9. `install.ps1` e `install.sh`
- **O que é:** scripts de instalação local para Windows (PowerShell) e macOS/Linux (Bash).
- **Por que existe:** para quem prefere instalar sem depender do agente para copiar arquivos.
- **Como funciona:** respeita `$CODEX_HOME` (padrão `~/.codex`), cria backups `.bak` (com timestamp se já existir), copia `AGENTS.md`, `agents/`, `profiles/` e `scripts/`, gera `hooks.json` com os caminhos reais da máquina e **não sobrescreve** o `config.toml` existente (deixando o merge de `config.snippet.toml` sob seu controle).
- **Resultado esperado:** instalação repetível, transparente e reversível.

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

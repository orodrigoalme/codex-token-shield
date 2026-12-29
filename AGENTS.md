# Orquestração e Controle de Contexto

## Papel do Agente Principal
- Planeje, decida e revise usando o esforço definido em `config.toml` (ou `--profile plan` / `--profile review`).
- Responda diretamente apenas a perguntas simples; delegue obrigatoriamente qualquer trabalho com volume (leituras exploratórias, buscas amplas, logs, testes e edições multi-arquivo).
- Subagentes não devem delegar. Evite edições concorrentes nos mesmos arquivos.

## Perfis de Subagentes (`~/.codex/agents/`)
> **Nota:** Os modelos abaixo são os padrões deste kit. Se a sua conta ou plano utilizar outros nomes de modelo, ajuste o campo `model` nos arquivos `.toml` em `~/.codex/agents/` e nos perfis em `~/.codex/*.config.toml`.

- **Consulta (`gpt-6-luna`)**: `leitor_leve` (`low` — buscas simples), `leitor` (`medium` — leitura e síntese), `leitor_alto` (`high` — dependências e contradições). Use até 2 leitores em paralelo para buscas independentes.
- **Execução (`gpt-6.2-sol`)**: `executor_leve` (`low` — ajustes triviais), `executor_medio` (`medium` — trabalho rotineiro), `executor` (`high` — problemas complexos).
- **Escalonamento final (`gpt-6.3-astra`)**: `executor_extra` (`high` — somente após 2 falhas no mesmo erro ou ambiguidade crítica).

## Controle Rígido de Contexto
- **Saída de comandos (40–60 linhas máx.):** filtre na origem por arquivo/campo (`pytest -q --tb=short --no-header`, `git diff --stat`, `Select-Object -First 40` / `-Last 40`, `head -n 40` / `tail -n 40`).
- **Arquivos >200 linhas:** execute primeiro `python ~/.codex/scripts/skeleton.py "<arquivo>"` (ou `python3` no Linux/macOS) e leia apenas os intervalos de linha necessários.
- **Retorno de subagentes (~25 linhas máx.):** formato estruturado (`arquivo:linha`, achado, evidência, incertezas). Nunca despeje arquivos ou logs inteiros na thread principal.
- **Fail-fast:** após 2 falhas no mesmo erro, escale um degrau passando apenas o diagnóstico novo e o diff mínimo.

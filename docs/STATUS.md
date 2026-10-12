# STATUS — DEAD AIR

_Atualize este arquivo ao fim de cada bloco de trabalho. Uma sessão nova deve conseguir continuar só a partir dele._

## Fase atual

**Fase 0 — Pré-produção:** ainda não iniciada. O roteiro completo está em `PROMPT_MESTRE.md`.

## Próxima tarefa

Ler `PROMPT_MESTRE.md` e executar a Fase 0 até o Portão A.

## Feito

### 11/10/2026 — Preparação do ambiente (sessão de setup)

**Ferramentas**
- Godot 4.6.2 (já existia em `/Applications/Godot.app`), com `$GODOT` definido em `.claude/settings.json`.
- git na branch `main`, com LFS configurado em `.gitattributes`.
  - Backup no repositório **privado** https://github.com/amthedev/dead-air.
  - Primeiro commit `30dd1a6` já enviado.
- Projeto Godot criado em `project.godot` (Forward+, 1920×1080). Pastas fora do importador marcadas com `.gdignore`.

**Pipeline do Meshy**
- `tools/meshy/meshy.py`: cria a tarefa, espera, baixa o resultado, registra no ledger e mantém a reserva de créditos.
  - Testado de ponta a ponta com um rádio em `meshy-t2`: 5 créditos, resultado em `assets_src/meshy/pipeline-test-radio/`.
- `tools/meshy/meshy-docs.txt`: documentação completa do Meshy, para consulta offline.
- `tools/meshy/animation_library.json`: cache das 678 animações prontas.

**Inspeção e importação**
- `dev/capture.tscn` + `dev/capture.gd`: renderizam uma cena ou um modelo em PNG e geram um relatório. Testado com o rádio.
- `scripts/tools/meshy_post_import.gd`: script padrão de importação (definido em `[importer_defaults]` no `project.godot`). Gera as normais que faltam.
  - **Descoberta:** os GLBs sem textura do Meshy vêm sem normais.
  - Testado: a importação corrige o modelo.

**Configuração do Claude Code**
- `.claude/settings.json`: modelo `claude-opus-5-5` e esforço `high` para este projeto.
- `.claude/settings.local.json`: chave do Meshy (não vai para o git).

## Em andamento

Nada.

## Decisões

| Data | Decisão | Por quê |
|---|---|---|
| 11/10/2026 | Godot 4.6 em vez de Unreal 5 | A IA consegue editar tudo em texto e testar sozinha; o Unreal não cabe no disco (~20 GB livres) nem na RAM (16 GB). |
| 11/10/2026 | Estilo realista sombrio | Escolha do Allan. |
| 11/10/2026 | Sem o MCP do Meshy; geração só pelo `meshy.py` | Garante o ledger, a reserva de créditos e downloads antes dos 3 dias de retenção. |

## Problemas abertos

- Export templates do Godot não instalados (~1 GB). Instalar quando for gerar builds.

## Créditos do Meshy

- Saldo: 1095 de 1100. Renova em 11/11/2026.
- Gasto: 5, no teste do pipeline.

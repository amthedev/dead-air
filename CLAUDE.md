# DEAD AIR — manual de operação do projeto

Jogo de investigação sistêmica com suspense psicológico, feito em **Godot 4.6** para lançar na **Steam**. Todo modelo 3D vem da **API do Meshy**. Quem programa e produz é o Claude; quem decide e testa é o Allan.

## Fontes de verdade (leia antes de agir)

| Arquivo | Para quê |
|---|---|
| `DEAD_AIR.md` | Design: história, mecânicas, capítulos e as restrições "não pode parecer FNAF". |
| `PROMPT_MESTRE.md` | Missão, barra de qualidade, fases e portões de aprovação. |
| `docs/STATUS.md` | **Estado atual e próxima tarefa.** Leia no início de toda sessão e atualize no fim de cada bloco de trabalho. |
| `docs/PONTOS_CEGOS.md` | O que a IA não vê, não ouve e não sente, e como medir no lugar. Leia antes de mexer em qualquer coisa que se veja ou se ouça. |
| `docs/` (criados na Fase 0) | `ART_BIBLE.md`, `TECH_DESIGN.md`, `ASSET_LIST.md`, `MISSION_01.md` |

## Máquina (do Allan)

- Mac com chip **M4, 16 GB de RAM**, macOS 26.
- **Disco:** ~65 GB livres em 12/10/2026, depois que o Allan liberou espaço. Rode `df -h /` antes de downloads grandes e avise o Allan se ficar abaixo de 10 GB.
- **Godot 4.6.2** em `/Applications/Godot.app`. A variável `$GODOT` aponta para o binário (definida em `.claude/settings.json`).
- Já instalados: Python 3.14, Node 22, git + git-lfs, gh, uv e Homebrew.
- Não instalados:
  - **Blender:** se precisar, `brew install --cask blender`, mas confira o disco antes.
  - **Export templates do Godot (~1 GB):** só são necessários para gerar builds. Instale na fase de build.
- **Chaves do Meshy (duas contas):**
  - `MESHY_API_KEY` (conta 1) e `MESHY_API_KEY_2` (conta 2), definidas em `.claude/settings.local.json`, com cópia em `.env`.
  - O `meshy.py` cria na conta 1 enquanto houver saldo (mais a reserva) e passa para a conta 2 depois.
  - Uma tarefa feita a partir de outra (`input_task_id`, `rig_task_id`...) fica na conta da tarefa original.
  - O ledger guarda o número da conta, nunca a chave.
  - Nunca coloque uma chave em arquivos versionados.

## Comandos

```bash
# Importar/reimportar assets e atualizar o cache do projeto (headless)
$GODOT --headless --path . --editor --quit

# Rodar todos os testes (GUT, headless). Código de saída 0 = tudo passou
tools/run_tests.sh

# Checar a sintaxe de um script
$GODOT --headless --path . --check-only --script res://caminho/script.gd

# Rodar o jogo (ou uma cena específica)
$GODOT --path .
$GODOT --path . res://scenes/alguma_cena.tscn

# Capturar uma cena em PNG (abre uma janela por ~2 s na tela do Allan; é esperado)
$GODOT --path . res://dev/capture.tscn -- --scene=res://scenes/x.tscn --out=dev/out/x.png --wait=2

# Inspecionar um modelo (sem importar): 4 ângulos + relatório (triângulos, tamanho em metros, materiais, clipes)
$GODOT --path . res://dev/capture.tscn -- --model=assets_src/meshy/<slug>/<pasta>/model.glb --out=dev/out/<slug>.png
#   opcional: --anim="<nome do clipe>" --anim-time=0.5 para posar personagens animados

# Meshy (sempre por aqui; veja abaixo)
python3 tools/meshy/meshy.py --help
```

```bash
# Encaixar com precisão as peças vivas sobre os consoles (mostradores, lâmpadas, ponteiros).
# Rode de novo sempre que trocar o modelo de um console ou acrescentar uma peça em data/console_overlays.json
$GODOT --path . res://dev/fit_overlays.tscn

# Ruído na imagem: quadros seguidos de 8 vistas (paradas, ou girando com --pan=0.05) e o relatório
# (cintilação entre quadros, granulado em áreas lisas, "chiado" em movimento; mapas de calor em dev/out/noise)
$GODOT --path . res://dev/noise_audit.tscn -- --tag=x [--pan=0.05] [--probe=...]
uv run --with numpy --with pillow python3 tools/noise_report.py dev/out/noise x

# Qual luz desenha um pedaço da imagem (sombra serrilhada, mancha): desliga a sombra de cada luz por vez
$GODOT --path . res://dev/probe_shadow_light.tscn -- --focus=<console> --rect=x,y,w,h [--probe=...]

# "Amassado" de cada modelo (índice em graus) antes e depois de MeshFixes.smooth_crumples
$GODOT --headless --path . --script res://dev/mesh_quality.gd [-- --only=<nome>]

# Som (a IA não ouve: mede). Gerar os arquivos de assets/audio/sfx, medir (volume, pico, emenda de loop,
# graves que somem no notebook, espectrograma em PNG para olhar) e recalcular o reverb das salas
uv run --with numpy --with scipy python3 tools/audio/foundry.py [nome ...]
uv run --with numpy --with scipy --with pillow python3 tools/audio/report.py assets/audio/sfx --png=dev/out/audio/png
uv run --with numpy --with scipy python3 tools/audio/reverb_fit.py
# Gravar a mixagem real do jogo (headless, tempo real); --impulse mede o reverb da sala (report.py --rt60)
$GODOT --headless --path . res://dev/audio_capture.tscn -- --scene=res://scenes/station/station.tscn --secs=8 --out=dev/out/audio/x.wav [--impulse] [--view=...]

# Inspeção de cenários: objetos flutuando, atravessando ou com faces piscando (também roda nos testes)
$GODOT --headless --path . res://dev/qa_world.tscn -- --target=bridge|yard|metro|tunnel|station [--mission=m02] --nomerge
```

**Olhe as capturas.** Abra o PNG com a ferramenta Read e avalie a imagem. Nunca diga que algo "ficou bonito" ou "funciona" sem ter capturado e olhado.

## Pipeline do Meshy (regras obrigatórias)

### Ferramentas

- Toda chamada que **cria** tarefa passa por `tools/meshy/meshy.py`. Ele:
  - registra cada tarefa em `assets_src/meshy/ledger.jsonl`;
  - mantém uma reserva mínima de créditos (`--reserve`, padrão 50);
  - espera a tarefa terminar e baixa tudo antes dos 3 dias de retenção do Meshy.
- Não use curl nem o MCP para criar tarefas, porque isso pula o registro de gastos. O MCP do Meshy não foi instalado de propósito.
- Documentação completa offline: `tools/meshy/meshy-docs.txt`. Use `grep` nela antes de inventar parâmetros. Online: https://docs.meshy.ai/llms.txt

### Comandos principais

```bash
python3 tools/meshy/meshy.py balance
python3 tools/meshy/meshy.py estimate image-to-3d -p input_task_id=<id> -p texture_resolution=2k
python3 tools/meshy/meshy.py create <endpoint> --slug <nome> -p chave=valor ...   # cria, espera e baixa
python3 tools/meshy/meshy.py pending      # tarefas sem resultado final
python3 tools/meshy/meshy.py resume       # retoma todas as pendentes (NUNCA recrie uma tarefa que deu timeout)
python3 tools/meshy/meshy.py ledger       # quanto já foi gasto, por asset
python3 tools/meshy/meshy.py library walk injured   # busca nas 678 animações prontas
```

- **Endpoints:** text-to-3d, image-to-3d, multi-image-to-3d, text-to-image, image-to-image, remesh, retexture, uv-unwrap, convert, resize, rigging, animations, text-to-motion, auto-split.
- **`balance`** mostra as duas contas e o total. As regras de aprovação abaixo valem para o **total** das duas contas.
- **Valores de `-p`:** são lidos como JSON quando possível, por exemplo `-p 'target_formats=["glb"]'`.
- **Arquivos locais:** um caminho local em `image_url`, `model_url` etc. é enviado automaticamente como data URI.

### Créditos

- O plano Pro tem **1100 créditos por mês**, renovados todo dia 11.
- O plano de gastos fica em `docs/ASSET_LIST.md`, com a estimativa de cada asset.
- **Peça aprovação ao Allan** para:
  - qualquer lote acima de 150 créditos;
  - qualquer gasto quando o saldo estiver abaixo de 300;
  - usar `--force`.
- Tabela de custos (outubro/2026):

| Item | Créditos |
|---|---|
| text-to-3d: preview / refine | 20 / 10 |
| image-to-3d com textura | 30 (8K: 35) |
| `meshy-t2` (low-poly com topologia limpa) | 5, ou 15 com textura |
| Geometria Ultra (`geometry_resolution` 2k/4k) | +5 |
| text-to-image | 3–9 |
| rigging | 5 |
| animations | 3 por ação (até 10 por pedido, num arquivo só) |
| text-to-motion | swift 3 / prime 10 |
| remesh, uv-unwrap | 5 cada |
| convert, resize | 1 cada |
| auto-split (cortar um modelo em partes; perde a textura, que o `dev/articulate.tscn` recupera) | 10 |

### Fluxo de um asset

1. **Gerar.** Os resultados ficam em `assets_src/meshy/<slug>/<endpoint>_<id8>/`. Essa pasta é ignorada pelo Godot e versionada no git LFS.
2. **Inspecionar** com `dev/capture.tscn --model=...`, comparando com o `ART_BIBLE.md`, a escala em metros e o número de triângulos. Um asset ruim ganha **no máximo uma nova tentativa** com o mesmo prompt. Depois disso, repense o prompt ou a abordagem.
3. **Promover:** copie o GLB aprovado para `assets/models/<categoria>/<nome>.glb`. A importação roda `scripts/tools/meshy_post_import.gd` automaticamente, que gera as normais que faltam. Os GLBs sem textura do Meshy (como os do `meshy-t2`) vêm **sem normais**.
4. Depois de promover, rode a importação headless e capture o asset numa cena do jogo. As texturas do modelo precisam ir comprimidas para a GPU: `tools/run_tests.sh` já roda `python3 tools/compress_textures.py` antes do import; se for só importar, rode-o antes (sem ele, cada textura 2K ocupa 21 MB de memória de vídeo em vez de 3–5 MB).
5. Correções de escala e material ficam em `data/asset_fixes.json`. Todo modelo "duro" do Meshy leva `"smooth": [4, 30]` (40 nas peças redondas), que tira o sombreamento amassado; `"drop_islands": 0.004` apaga fragmentos soltos. **Depois de editar esse arquivo, rode `tools/reimport_fixes.sh`**: o Godot só reimporta um modelo quando o próprio `.glb` muda.

### Regra de estilo (Allan)

- Todo objeto novo no **modo realista** (`ai_model: latest`); **nunca `meshy-t2`** em objetos visíveis (fica com cara de "massinha de modelar").
- Antes de gerar, pense nas **peças que vão se mexer**; elas são separadas com Auto Split `by_parts` e montadas com `dev/articulate`.

### Limitações conhecidas do Meshy

- **Rigging** só funciona em humanoides e quadrúpedes com textura e até 300 mil faces.
- **O robô de manutenção não é humanoide.** Gere-o em partes separadas (chassi, rodas/esteiras, cabeça-câmera) e anime por código no Godot.
- **A API bloqueia CORS:** nunca chame o Meshy de dentro do jogo; a geração é sempre offline, por este script.
- **Arquitetura** (paredes, corredores, salas) não é ponto forte do Meshy. Construa a estrutura modular no Godot com malhas simples e materiais PBR, e use o Meshy para objetos, equipamentos, personagens e peças de destaque.

## Acabamento (obrigatório, pedido do Allan)

- Padrão: `docs/ACABAMENTO.md`. Toda ação animada tem de ter contato real, tempo certo (o efeito só depois da causa), peso, colisão e luz com corpo. Nenhuma exceção porque algo "ficou bonito".
- Depois de mexer em qualquer coisa que se mova ou apareça na tela, rode o agente **`inspetor-acabamento`** (`.claude/agents/inspetor-acabamento.md`) sobre a ação inteira e corrija o que ele achar **antes** do commit.
- Gravações e capturas usam **no máximo 2 janelas do Godot ao mesmo tempo no Mac inteiro**, somando todas as sessões: mais que isso trava o Mac por falta de memória.
  - Abra toda janela pelo `tools/godot_slot.sh`, que espera uma vaga, por exemplo: `tools/godot_slot.sh $GODOT --path . --write-movie ...`.
  - `tools/godot_slot.sh --count` mostra quantas janelas estão abertas.
  - Rodadas `--headless` não contam.

## Convenções de código

- **GDScript 2 com tipagem estática** em tudo:
  - arquivos em `snake_case`;
  - `class_name` em PascalCase;
  - sinais no passado (`power_changed`).
- **Conteúdo orientado a dados:**
  - sinais, evidências, eventos, diálogos e missões ficam em Resources (`.tres`) ou JSON em `data/`;
  - nunca fixos no código;
  - a lógica de simulação (Causalidade de Sinal, energia, tempo) fica separada dos nós visuais e é testável sem tela.
- **Texto visível ao jogador** sempre via `tr()` com chaves, com PT-BR e EN desde o início (CSV em `data/i18n/`).
- **Estrutura de pastas:**

| Pasta | Conteúdo |
|---|---|
| `scenes/` | Cenas |
| `scripts/` | Código; `scripts/tools/` para utilitários |
| `data/` | Conteúdo |
| `assets/` | Arquivos que o jogo usa |
| `assets_src/` | Fontes brutas, ignoradas pelo Godot |
| `dev/` | Ferramentas de desenvolvimento, excluídas do export |
| `tests/` | Testes |

- **Testes:** use o framework GUT. Todo sistema de regras tem testes rodando headless.
- **Commits:**
  - pequenos, a cada etapa concluída e verificada, seguidos de `git push`;
  - o remoto é o repositório privado `origin` = https://github.com/amthedev/dead-air;
  - binários vão para o LFS automaticamente (`.gitattributes`);
  - nunca faça commit de `.env` ou `.claude/settings.local.json`.

## Comunicação com o Allan

- Escreva em **português**, de forma direta e em linguagem simples.
- Relate o que foi feito, o que foi verificado (com capturas quando houver visual), o que falta e o que precisa da decisão dele.
- **Só o Allan pode:** criar contas, pagar (Steamworks US$100, Apple Developer US$99), assinar termos, contratar pessoas, definir preço e data e publicar na Steam. Prepare tudo e peça a ação dele.

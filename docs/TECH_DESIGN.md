# TECH DESIGN — DEAD AIR

_Arquitetura técnica. Godot 4.6.2, Forward+, GDScript 2 com tipagem estática. Escrito na Fase 0; cada sistema é validado na Fase 1. Para a missão de referência, veja `MISSION_01.md`._

## 1. Princípios

1. **A simulação é separada da apresentação.**
   - Toda regra fica em classes `RefCounted` puras em `scripts/sim/`: relógio, energia, sinais, Hellem, rotas e desfechos.
   - Essas classes não conhecem nós nem cenas e rodam headless no GUT.
   - Os nós visuais só **leem** o estado e **enviam intenções**.
2. **Intenções (padrão Command).**
   - Toda ação do jogador que muda o mundo vira um `Intent`, por exemplo `{type: "power.toggle", load: "pump"}` ou `{type: "radio.say", option: "trust_me"}`.
   - O `Intent` é aplicado em `Simulation.apply(intent)`.
   - **Benefícios:**
     - determinismo;
     - testes de "jogada roteirizada";
     - reprodução de bugs (o log de intenções com horário é salvo junto com o save);
     - salvar e carregar sem estado escondido nos nós.
3. **Conteúdo em dados.**
   - Missões, sinais, fatos, eventos, cargas de energia, rotas e diálogos ficam em `data/`, nunca no código.
   - Um teste de validação carrega todos os dados e confere cada referência.
4. **Texto só por `tr()`.** Chaves em `data/i18n/*.csv` com colunas `keys,en,pt_BR`.
5. **Interfaces no mundo.** Telas são SubViewports em malhas, e o feedback é físico (relé, lâmpada, ponteiro, som).

## 2. Estrutura de pastas

```
scripts/
  sim/                 # regras puras (RefCounted), 100% testáveis
    simulation.gd        # raiz de composição: step(dt), apply(intent), to_dict()/from_dict()
    world_state.gd       # fatos verdadeiros, flags, confiança
    mission_clock.gd     # tempo de jogo, escala, saltos, eventos agendados
    power_grid.gd        # cargas, capacidade, disjuntor, prioridades, travas
    signal_graph.gd      # sinais, afirmações, dependências, conflitos, descoberta
    condition.gd         # avaliador de condições em JSON
    event_scheduler.gd   # eventos por horário e por condição
    mara_agent.gd        # paciência, confiança, aceitação de rotas, posição na rota
    route_model.gd       # segmentos, tempos, requisitos, perigos
    robot_model.gd       # bateria, intensidade de sinal, latência (os números; o movimento é do nó)
    outcome_resolver.gd  # desfecho a partir do estado
    intent.gd            # tipos e validação de intenções
  autoload/            # singletons finos sobre a simulação e os serviços
  station/             # jogador, interagíveis, consoles, telas
  city/                # sets da cidade vistos pelas câmeras
  robot/               # nó do robô, controle, câmera
  ui/                  # menus, legendas, telas de CRT (Controls)
  tools/               # utilitários de editor e importação
data/
  missions/m01/        # mission.json, facts.json, signals.json, events.json, power.json, routes.json
  dialogue/            # m01_mara.dialogue
  i18n/                # strings.csv, dialogue.csv
  asset_fixes.json     # correções de material na importação
tests/
  unit/                # um arquivo por classe de sim/
  data/                # validação de dados e chaves de tradução
  scenarios/           # jogadas roteirizadas, do início ao desfecho
```

## 3. Autoloads

Ficam finos, porque a lógica mora em `scripts/sim/`.

| Autoload | Responsabilidade |
|---|---|
| `Sim` | Dono da `Simulation`. Avança o tempo em `_process` (passo fixo de 0,1 s de jogo), recebe `intent()` e repassa os sinais Godot (`power_changed`, `signal_discovered`, `conflict_detected`, `mara_line_requested`, `clock_ticked`, `mission_ended`). Pausa junto com o jogo. |
| `Settings` | Lê e grava `user://settings.cfg`. Cuida de gráficos, áudio, controles remapeados, idioma, legendas, acessibilidade e sensibilidade. Aplica tudo no início. |
| `SaveSystem` | Slots em `user://saves/slot_<n>.json`, autosave, versionamento e migração. |
| `AudioDirector` | Buses, camadas de ambiente, geradores procedurais (estática, zumbido, relés) e ducking quando Hellem fala. |
| `DialogueBridge` | A única porta entre os diálogos e a simulação. As condições **leem** do `Sim`; as mutações só **enviam intenções**. |
| `InputHints` | Ícones e textos de controle conforme o dispositivo ativo (teclado ou controle). |

## 4. Save/load

- **O que é salvo:**
  - `Simulation.to_dict()`: relógio, energia, fatos, sinais descobertos, estado de Hellem, robô, flags e confiança;
  - a posição e a rotação do jogador e a sala atual;
  - o log de intenções.
- **Formato:** JSON legível, com `save_version` inteiro. Cada mudança de formato ganha uma função `migrate_vN_to_vN+1` com teste.
- **Quando salvar:**
  - autosave em marcos da missão (primeiro contato, decisão tomada, Eco);
  - autosave a cada 5 min de jogo;
  - salvar manualmente no menu de pausa, fora do modo de foco.
- **Estado dos nós:** os nós reconstroem seu estado a partir da simulação ao carregar, por exemplo a alavanca na posição de "ligado" se a carga está ligada. Nenhum nó guarda estado próprio que precise ser salvo.
- **Steam Cloud (Fase 5):** sincroniza a pasta `user://saves/`.
- **Testes:**
  - ida e volta (`to_dict` → `from_dict` → `to_dict` precisa dar o mesmo resultado);
  - carregar no meio de uma jogada roteirizada precisa dar o mesmo desfecho.

## 5. Causalidade de Sinal

O coração do jogo. O jogador nunca vê a verdade diretamente; vê **sinais** que afirmam coisas sobre **fatos**.

### 5.1 Modelo

```
Fact        id, value, since                      # a verdade (world_state)
Source      id, kind (camera|sensor|broadcast|document|person|recording|robot),
            relay_chain [R3...], clock_offset, reliability_model
Signal      id, source, observed_at, received_at, claims[{fact, value}],
            depends_on[signal ids], reveal_conditions, metadata_keys, power_load?
Discovery   signal id, discovered_at, how (intent que revelou)
```

- **`claims`:** o que o sinal afirma. Pode divergir da verdade, por defeito da fonte ou por dependência de outro sinal falso.
- **`depends_on`:** sinais derivados, como o boletim que depende da CAM-01. É o que o jogador descobre ao abrir os metadados. Fica oculto até ser revelado (`metadata_keys`).
- **`observed_at` e `received_at`:** permitem as anomalias de tempo. A CAM-03 tem `observed_at` no futuro, e a fita TX foi "recebida" antes de ser "gravada".
- **Confiabilidade:**
  - nunca é um número mostrado ao jogador;
  - o modelo de confiabilidade da fonte (congelado, defasado, obsoleto, ruidoso sob condição) gera as **pistas observáveis**: postes acesos, carimbo, contador de quadros parado, ruído com a bomba ligada.

### 5.2 Derivação e conflitos

1. A cada mudança de estado (energia, tempo, ação), o `SignalGraph` recalcula o **valor apresentado** de cada sinal ativo. Exemplos: o VS-N1 vira "ruído" com a bomba ligada; o SG-N2 só lê depois do aquecimento.
2. **Conflito:** dois sinais descobertos que afirmam valores diferentes para o mesmo fato. Ele aparece no Quadro como `CONFLITO: ponte.pista — S02 intacta × S03 comprometida`, sem dizer qual lado está certo.
3. **Dependências:** se um sinal depende de outro, o Quadro (depois de revelado) liga os dois. Duas fontes que concordam, mas são dependentes, contam como **uma**.

### 5.3 Grafo de eventos

- **Eventos de missão** (`events.json`): são disparados por **horário** (`at: "03:24"`) ou por **condição** (`when: {...}`).
- **O que um evento pode fazer:**
  - mudar fatos;
  - liberar sinais;
  - pedir falas de Hellem;
  - agendar outros eventos.

**Condições em JSON** (avaliador próprio, sem `Expression`, para ser seguro e testável):

```json
{"all": [
  {"fact": "route.chosen", "eq": "walkway"},
  {"fact": "ponte.portao_passarela", "eq": "open"},
  {"not": {"clock_after": "04:12"}}
]}
```

Operadores: `all`, `any`, `not`, `eq`, `neq`, `gte`, `lte`, `clock_after`, `clock_before`, `discovered`, `power_on`, `flag`.

### 5.4 Resolução do estado do mundo

O `OutcomeResolver` é uma função pura de `world_state` mais a posição de Hellem na rota, chamada a cada passo:
- Um segmento de rota com perigo (o vão P1–P2) que Hellem atravessa gera o evento de desabamento.
- Se o relógio chega ao Eco com Hellem num segmento ao ar livre, o resultado é **Silêncio**.
- Se Hellem chega a um segmento seguro (elevador descido ou túnel), o resultado é **Travessia** ou **Rota longa**.

O desfecho é **consequência do estado**, nunca de uma escolha de diálogo isolada.

## 6. Energia e relógio

**`MissionClock`:**
- conta o tempo de jogo em segundos desde o início da missão, com escala configurável (padrão 2,0);
- `skip(seconds)` serve para ações demoradas e processa, em ordem, todos os eventos no intervalo saltado;
- fica pausado no menu e em diálogos que exigem resposta (configurável por diálogo).

**`PowerGrid`:**
- **Cargas** (de `power.json`): `id`, `units`, `kind` (contínua | pulso | temporária), `priority`, `lock_seconds` (não pode desligar antes), `warmup_seconds` e `on_trip` (o que acontece quando o disjuntor desarma).
- **Capacidade:** demanda maior que a capacidade desarma o disjuntor, o que gera o evento `breaker_tripped`. Tudo desliga até o jogador rearmar fisicamente o disjuntor.
- **Cargas com prioridade** (ventilação): quando religam, derrubam a carga de menor prioridade ligada por último.
- **Acumuladores**, como o progresso de drenagem da bomba, com taxa de ganho e de perda.
- **Feedback físico obrigatório** (na camada de apresentação):
  - estalo de relé por carga;
  - ponteiro do amperímetro do gerador;
  - zumbido do gerador com o tom acompanhando a carga;
  - luzes que diminuem perto do limite.

## 7. Câmeras e gravações

- **Sets da cidade:**
  - cada local de câmera é uma cena 3D pequena em `scenes/city/m01/` (cabeceira leste, pátio, Linha Norte);
  - ela é instanciada dentro de uma `SubViewport` com `own_world_3d = true`, isolada do mundo da estação.
- **Estados do set:** um script `CitySet` expõe estados vindos da simulação (postes, chuva, portão, vagão, Hellem) e linhas do tempo (`AnimationPlayer`) para as gravações.
  - O feed **congelado** da CAM-01 é o set no estado "D1 23:46" com as animações pausadas.
  - Uma **gravação** é o set mais a animação no horário do carimbo. Não existe vídeo pré-gravado.
- **Tratamento:** 640×480, com o shader de feed (ART_BIBLE §7). `signal_quality` vem do `SignalGraph` (relé, distância, Eco). O carimbo é um texto da fonte, com o horário do sinal e não do relógio da estação.
- **Desempenho:**
  - só a câmera em foco renderiza em taxa cheia, limitada a 15 fps (o que também dá a cara de CCTV), com `UPDATE_ONCE` disparado por timer;
  - as outras telas visíveis atualizam a 2 fps;
  - as que não estão visíveis ficam com `UPDATE_DISABLED`.
- **Deck de fita (Arquivo):** play, pausa, rebobinar, avançar e o botão de *tracking*. Em fita danificada, o *tracking* certo estabiliza a imagem: um minijogo curto e físico, num botão giratório.
- **Gotchas do Godot 4.6** (pesquisados):
  - `ViewportTexture` tem caminho relativo à raiz da cena;
  - a sombra de luzes omni/spot numa SubViewport exige `positional_shadow_atlas_size > 0`;
  - a textura só fica válida depois de `RenderingServer.frame_post_draw`.

## 8. Mapa

- **Mesa de mapa** na Sala de Rádio: uma CRT vetorial grande, com uma SubViewport 2D (`Node2D` com `_draw`).
- **Camadas:**
  - **Oficial:** `S05`, desatualizada.
  - **Observada:** os fatos que o jogador confirmou ao marcar sinais no Quadro.
  - **Rotas:** os segmentos de `routes.json`, com o tempo estimado de Hellem e os requisitos (portão, energia, elevador).
- **Interação:** o jogador seleciona uma rota e a "propõe" a Hellem pelo rádio. A rota vira uma opção de diálogo; o mapa não decide nada sozinho.
- **Posição de Hellem:** é aproximada. O ponto mostra a última posição que ela relatou e a hora do relato, não um GPS.

## 9. Rádio e diálogo

- **Rádio:**
  - mostrador de frequência (140–175 MHz) com ponteiro físico;
  - cada emissora (Hellem, boletim, ruído do Eco, frequências mortas) tem frequência, largura e intensidade;
  - a sintonia controla a mistura entre estática procedural e sinal.
- **Microfone:** um botão (PTT) físico. Responder é segurar o botão e escolher a opção na CRT do console.
- **Plugin de diálogo: Dialogue Manager 3.10.4** (MIT, a última versão para Godot 4.6; a 3.10.5 e a 4.x exigem o Godot 4.7).
  - **Por quê:**
    - roteiro em texto com ramificações e condições, bom para escrever e revisar;
    - IDs estáticos `[ID:m01.mara.ask_gate]` que viram chaves de tradução e de voz;
    - exporta CSV e POT;
    - funciona **sem o balão padrão**: o laço `get_next_dialogue_line()` entrega texto e respostas, e nós desenhamos na CRT.
  - **Regras de uso:**
    - condições só chamam `DialogueBridge` (somente leitura);
    - mutações só chamam `DialogueBridge.intent(...)`;
    - a lógica de confiança e de aceitação de rotas fica no `HellemAgent`, nunca no `.dialogue`;
    - as respostas "Como você sabe?" são geradas pelo `DialogueBridge` a partir dos sinais descobertos.
  - **Plano B:** se o spike da Fase 1 (meia sessão) mostrar problema, um grafo de diálogo próprio em JSON com o mesmo `DialogueBridge`.
- **Legendas:**
  - aparecem na CRT do console e também numa faixa de legenda (acessibilidade), com tamanho e fundo ajustáveis;
  - ritmo de 15 caracteres/s (ajustável);
  - fragmentos com ruído aparecem como `[ruído]`.
- **Voz da Hellem:** decisão do Allan no Portão A. A arquitetura aceita as três opções. Cada fala tem um ID estático; se existir `res://assets/audio/voice/<lang>/<id>.ogg`, toca, e senão a fala sai com a "voz de rádio" procedural (bipes e estática modulada pelo ritmo do texto).

## 10. Robô

- **Cena:** o túnel de serviço é uma cena 3D própria, vista por SubViewport com mundo próprio (`own_world_3d`), igual aos sets da cidade.
- **Nó:** `CharacterBody3D` com controle de tanque, farol, braço (interação contextual: volante da V-3, conector da junção) e câmera.
- **Montagem:** as partes do Meshy (chassi com esteiras, cabeça-câmera, braço) são unidas no Godot. As esteiras são animadas por UV ou shader e a cabeça e o braço por código (o robô não é humanoide, então não usa rig do Meshy).
- **`RobotModel`** (simulação):
  - a bateria gasta conforme movimento e farol;
  - a intensidade de sinal vem da distância pelo caminho, com atenuação por curva (pontos de relé numa `Curve3D`) e o Eco zerando tudo;
  - a latência de comando cresce com a perda de sinal;
  - o "retorno" refaz o caminho gravado.
- **Entrada com atraso:** uma fila de comandos com carimbo de hora, consumida depois de `latency` segundos. O jogador sente a distância.

## 11. Idiomas, configurações e entrada

**Idiomas:**
- CSV UTF-8 (sem BOM) em `data/i18n/`, cabeçalho `keys,en,pt_BR`, registrado em *Project Settings › Localization*;
- o padrão é o idioma do sistema, com troca nas configurações em tempo real;
- **teste:** toda chave usada em dados, cenas e diálogos existe nas duas colunas, sem célula vazia.

**Configurações** (`user://settings.cfg`):

| Grupo | Opções |
|---|---|
| Gráficos | Modo de janela, resolução, V-Sync, limite de fps, escala de renderização (FSR 2.2 para o Steam Deck), qualidade (sombras, neblina, SSIL/SSAO, resolução das telas), FOV |
| Áudio | Volume por bus (Mestre, Ambiente, Efeitos, Rádio, Voz, Música), legendas ligadas/desligadas |
| Controles | Remapeamento de teclado e de controle, sensibilidade, inverter Y, vibração |
| Acessibilidade | Tamanho e fundo de legenda, reduzir flashes e efeitos (desliga grão, aberração e tremulação), segurar ou alternar para correr e mirar, opção de pausar o relógio em diálogos |
| Idioma | Português (Brasil) / English |

**Entrada:**
- **Ações no InputMap:** `move_*`, `look_*`, `interact`, `flashlight`, `focus_exit`, `ptt`, `pause`, `robot_*`, `ui_*`. Cada ação tem atalhos de teclado e mouse e de controle (dispositivo −1, aceita qualquer controle).
- **Remapeamento:** `InputMap.action_erase_events` e `action_add_event`, salvos com `ConfigFile` e aplicados pelo `Settings` no início.
- **Modo de foco:**
  - ao interagir com um console, a câmera desliza até o ponto de foco e libera um cursor;
  - no controle, o cursor virtual é movido pelo analógico, com "imã" nos botões;
  - o clique é um raycast da câmera até a malha da tela, convertido em coordenada UV e enviado à SubViewport com `push_input`.
- **Godot 4.5+:** o controle usa SDL3. No 4.6, o clique do mouse não mostra mais o contorno de foco do controle.

## 12. Áudio

- **Buses:** Mestre › {Ambiente, Efeitos, Rádio, Voz, Música, UI}. O bus Rádio tem passa-banda (300–3400 Hz), distorção leve e compressor.
- **Procedural** (`AudioStreamGenerator`): estática de rádio com intensidade ligada à sintonia, zumbido elétrico com o tom acompanhando a carga do gerador, bipes de telemetria e o "Eco" (varredura grave e silêncio).
- **Amostras CC0** (registradas em `docs/CREDITS.md`): relés, passos em concreto, gotas, ventilação, porta blindada.
- **Silêncio intencional:** o Eco e o desabamento da ponte cortam o ambiente para quase zero.

## 13. Desempenho

| Plataforma | Meta | Como medir |
|---|---|---|
| PC médio (GTX 1660 / RX 580) | 60 fps em 1080p | Cena `dev/bench.tscn` com voo de câmera fixo pela estação mais as telas ativas. Grava fps, tempo de quadro e draw calls em `dev/out/bench.csv`. |
| Steam Deck | ≥ 30 fps estáveis em 800p | A mesma cena no Deck, ou no Linux com preset "Deck" como aproximação. **Medir no aparelho de verdade antes do lançamento.** |
| Mac M4 (desenvolvimento) | Referência diária | O mesmo benchmark a cada etapa de arte |

**Orçamentos iniciais:**
- até 3 SubViewports renderizando ao mesmo tempo, só uma a mais de 2 fps;
- até 6 luzes com sombra visíveis;
- neblina volumétrica em 64×64×48 no preset Deck;
- LODs automáticos do importador;
- oclusão com `OccluderInstance3D` nas paredes da estação.

**Recursos do 4.5/4.6 a usar:**
- shader baker na exportação, para evitar travadas de compilação no Steam;
- SMAA no preset baixo;
- o SSR reescrito, só onde houver poças.

## 14. Plugins

| Plugin | Versão | Uso | Quando |
|---|---|---|---|
| **GUT** | **9.6.1** (Godot 4.6; a 9.7 é para o 4.7) | Testes headless | Fase 1, primeira tarefa |
| **Dialogue Manager** | **3.10.4** (MIT) | Diálogos (seção 9) | Fase 1, com spike de validação |
| **GodotSteam** (GDExtension) | 4.18.x para Godot 4.6.2 (o projeto migrou para o Codeberg) | Conquistas, Cloud, rich presence | **Só na Fase 5** |

**Comando de testes:**

```bash
$GODOT --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Rode a importação headless antes (cache de `class_name`). O código de saída é 0 quando tudo passa.

**Exportação:**
- `addons/gut`, `dev/` e `tests/` ficam excluídos do pacote;
- os presets ficam em `export_presets.cfg`;
- os templates de exportação só serão instalados na fase de build.

## 15. Riscos técnicos

| Risco | Mitigação |
|---|---|
| Várias SubViewports pesando no Steam Deck | Atualização limitada a 15 fps e por timer, resolução 640×480, só uma em foco |
| Neblina volumétrica com fantasmas em luz que pisca | `volumetric_fog_energy = 0` nas luzes que piscam; reprojeção temporal ajustada |
| Dialogue Manager preso à versão para Godot 4.6 | Fixar a 3.10.4; migrar para a 4.x junto com o Godot 4.7, se for o caso |
| GLBs grandes no LFS (o GLB e as texturas extraídas pelo Godot duplicam o tamanho) | Texturas 2k por padrão; o console 4k custou ~65 MB entre GLB e texturas extraídas; monitorar a cota (10 GiB) |
| Simulação e apresentação dessincronizadas ao carregar | Os nós sempre se reconstroem a partir de `Sim`; teste de "carregar no meio" |

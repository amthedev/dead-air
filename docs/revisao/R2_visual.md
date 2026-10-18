# Revisão R2: visual e acabamento (17/10/2026)

As evidências estão em `/Users/allanmatheus/jogo/dev/out/acabamento/r2/`: quadros extraídos das gravações do Movie Maker (30 fps, 1280x720, que saíram em 1920x1080) e recortes ampliados. Os AVIs foram apagados.

Os scripts descartáveis ficaram no scratchpad da sessão, em `scratchpad/r2/`:
- `r2_fire.gd`: fogo e extintor;
- `r2_mind.gd`, `mind_dbg.gd`, `mind_dbg2.gd`: alucinação;
- `en.gd`: quadro em EN;
- `icom.gd`: legenda do interfone;
- `hwalk.gd`, `bonejump.gd`, `bonespd.gd`: laços da Hellem;
- `handpos.gd`.

Os primeiros minutos da noite 1 foram jogados pelo menu com `dev/human_play.gd`. Os saves do Allan foram comparados antes e depois e não mudaram.

O código estava com muitas mudanças não commitadas de outra sessão. Esta revisão vale para o estado da árvore em 17/10, por volta das 02:40–03:20.

## Parte 1: os itens da R1, um a um

| # | Item da R1 | Situação | Evidência |
|---|---|---|---|
| 1 | Pó sai do bico, opaco desde a boca | **Parcial.** Olhando para baixo, o jato nasce na boca e sobe como uma coluna. De lado e de frente para o bico, durante o jato inteiro, não aparece nenhum pó na boca: as partículas nascem com 6 mm (`grow0*0.08`) e só ficam visíveis longe dela. A cor é lilás-azulada, com cara de feixe de luz. | `crop_down_4.6.png` (coluna), `ext_mouth_sheet.png` e `ext_mouth_4.0.png` (boca sem pó a 4,0 s, 4,5 s e 6,0 s) |
| 2 | Boca da corneta aberta | **Corrigido no código** (`_open_mouth`). Em close, o interior arranhado ainda parece um disco; não consegui provar que está aberto pela imagem. | `ext_mouth_4.0.png` |
| 3 | Mangueira do avesso | **Corrigido.** A mangueira está preta e lisa, com 12 lados. Folga até o cilindro de 1,2 mm e saída a 8,3 mm do corpo (medido). | `ext_fp_4.0.png`, `crop_coupler_3.8.png` |
| 3b | Mangueira acoplada ao bico | **Acabamento.** A peça em L atrás da corneta mostra um furo aberto virado para o jogador, como um cano cortado. | `crop_coupler_3.8.png` |
| 4 | Extintor e bico seguros por mãos | **NÃO corrigido.** Em 1ª pessoa, o cilindro e a corneta flutuam sem mão nenhuma. De fora, o cilindro fica pendurado no ar a uns 40 cm do corpo do operador, sem mão na alça. | `ext_side_4.0.png`, `ext_fp_4.0.png` |
| 5 | Fogo do painel: línguas de chama, sem bola de luz nem pipoca | **NÃO corrigido.** Continua uma névoa laranja borrada sobre o topo do painel, com fiapos pálidos quase brancos. Não há língua de chama legível nem ponto de queima. De lado, a mancha de luz flutua no ar ao lado do painel. | `crop_fire_fp_2.8.png`, `crop_fire_far_3.4.png`, `ext_far_sheet.png` |
| 5b | Fumaça sem cortar a malha | **Corrigido** (proximity fade e emissor à frente). Não vi corte. | `ext_fp_9.5.png` |
| 6 | Pó em "contas" e sem colisão | **NÃO corrigido (as contas).** Girando enquanto borrifa, o jato vira uma fileira de bolinhas brancas separadas no ar. A colisão com o chão existe (heightfield), mas o pó não se espalha visivelmente na parede. | `crop_turn_4.6.png`, `ext_turn_sheet.png` |
| 7a | Pó aceso no escuro | **Corrigido** (`PER_PIXEL`). No apagão, o pó fica escuro. | `ext_fp_9.5.png`, `crop_turn_8.0.png` |
| 7b | Vulto escuro, nunca na luz | **Quebrado de outro jeito**, ver G2. A regra "nunca na luz" conta as luzes das câmeras CCTV, que ficam em outros mundos (SubViewports). Na sala principal, 831 de 900 pontos do chão contam como "iluminados", então o vulto quase nunca aparece. Quando aparece (forcei apagando essas luzes no teste), fica escuro sobre escuro e invisível, mesmo com a imagem realçada. | `mind_sheet.png`, `mindB_sheet.png`; saída de `mind_dbg2.gd` |
| 8 | Laços da Hellem sem tranco | **Corrigido.** Em 932 quadros de caminhada a 60 fps, nenhum pé passa de 5 m/s; o máximo é 4,4 m/s, no pé em balanço. Em `z/talk`, `z/radio`, `z/idle` e `Sit_and_Drink`, nenhum osso passa de 3 m/s em 25 s. O `z/talk` reinicia com mistura (sem salto). | `hwalk.log` e `bonejump.gd` no scratchpad |
| 8b | Pé plantado escorregando (novo) | **Médio.** O pé de apoio desliza 0,18 m/s na mediana e ~1 m/s no p90. | `hwalk.log` |
| 9 | Mochila no encosto | **Não confirmado.** De lado, a mochila encosta na concha da cadeira; pela imagem não dá para afirmar que atravessa. | `crop_backpack.png` |
| 10a | Caneca com café | **Corrigido.** O líquido é escuro dentro da caneca. | `crop_twomugs_8.png`, `mug_front_sheet.png` |
| 10b | Braço esticado ao beber | **NÃO corrigido.** De 2 a 3 s e de 8 a 10 s, a caneca fica com o braço todo esticado para o lado. | `mug_front_sheet.png` (quadros 1, 2, 8, 9) |
| 11 | Texto do cartão vazio do quadro dentro do cartão (PT e EN) | **NÃO corrigido.** O código novo (`autowrap` + `size`) não tem efeito: a frase sai do cartão, passa pela cortiça e é cortada pelo papel da direita, nas duas línguas. | `board_pt_4.5.png`, `board_en_4.5.png` |
| 12 | "(interfone)" com a Hellem perto | **Corrigido.** A 1,5, 3 e 4,5 m com linha de visão, `near()` dá verdadeiro e a legenda sai como "HELLEM  Tô indo.", sem "(interfone)". A 6 m ou mais (com parede no meio) volta o "(interfone)". | saída de `icom.gd` |
| 13 | Apagão: luz de emergência e ambiente mínimo | **Corrigido na sala do painel.** No apagão dá para ver painel, paredes, chão e extintor, e continua escuro e opressivo. **Na sala principal**, mais da metade da tela ainda fica preta pura quando se olha para o lado das estantes. | `ext_fp_9.5.png` (bom), `mind_sheet.png` (quadros 1, 2, 4, 5) |
| 14 | Lanterna no carregador | **Assentada**, com o LED verde aceso. Mas o carregador é feito de duas caixas lisas sem textura e a lanterna é um cilindro preto sem material (ver M3). | `charger.png` |
| 15 | "Outra Hellem" na CAM-01 às 03:25 da noite 5, dentro do jogo | **Corrigido.** Pelo filtro da câmera (IR com linhas de varredura), uma figura clara aparece em pé na cabeceira da ponte às 03:25:36 e se lê como pessoa. | `cam01_m05_sheet.png`, `crop_double_3.png` |

## Parte 2: defeitos (do mais grave ao menos grave)

### BLOQUEADOR

**B1. O fogo do painel não parece fogo.**
- **Onde:** capítulo 1, a primeira ação de perigo do jogo.
- **O que está errado:** é uma névoa laranja com bloom, com fiapos pálidos, e não chama. Qualquer vídeo ou captura da Steam com essa cena passa a impressão de jogo amador.
- **Evidência:** `crop_fire_fp_2.8.png`, `crop_fire_far_3.4.png`.
- **Correção:** `scripts/station/panel_fire_view.gd`, `_particles()` e `_tongue()`.
  - A textura procedural lisa (gota branca suave) não basta: use um flipbook de chama de verdade (CC0, 8x8) com `particles_anim_h_frames`/`v_frames` e `particles_anim_speed`.
  - Gradiente com núcleo amarelo saturado e borda laranja-avermelhada; nada de branco.
  - Alfa de pico 0,6–0,8 nas línguas, que hoje param em 0,32, e mais partículas pequenas na base.
  - Um decal de queimado/fuligem no painel e brasas (faíscas curtas e pontuais).
  - Baixar a energia do `OmniLight` (hoje até 5) e usar `light_size`/`shadow_blur` para a sombra do painel na parede não ficar um retângulo preto duro (`ext_fp_2.8.png`).

### GRAVE

**G1. Extintor sem mãos.**
- **Onde:** capítulo 1, ação do extintor, em 1ª pessoa e de fora.
- **O que está errado:** o cilindro e a corneta flutuam diante da câmera. Na vista externa, o cilindro fica no ar ao lado do corpo, sem pegada.
- **Evidência:** `ext_side_4.0.png`, `ext_fp_4.0.png`.
- **Correção:** `player_body.gd`, com uma pose Meshy de segurar o extintor e IK de pulso para `_held` e `_nozzle`; `extinguisher.gd`, prendendo o cilindro ao osso da mão direita. Ou, no mínimo, mostrar as luvas em 1ª pessoa como já acontece com a lanterna (`body_down_4.5.png` mostra que o corpo sabe fechar a mão num objeto).

**G2. Alucinação (vulto) praticamente desligada.**
- **Onde:** qualquer noite com a luz cortada, na estação.
- **O que está errado:** `MindEffects._lit()` (`scripts/station/mind_effects.gd`, linha 176) percorre `station.find_children("*", "Light3D")`, o que inclui as luzes dentro das SubViewports das câmeras CCTV (cidade em outro mundo). Spots de 24 m e omnis de 14 m dessas câmeras caem por cima das coordenadas da estação, e 831 de 900 pontos do chão contam como iluminados. Quando o vulto aparece, o shader `ALBEDO 0.006` sem contorno o deixa invisível contra o breu da sala principal (`mindB_sheet.png`, imagem realçada: nada).
- **Correção:**
  - em `_lit()`, pular as luzes que não estão no mundo do jogador (`if light.get_world_3d() != player.get_world_3d(): continue`);
  - colocar o vulto só onde o fundo tem luz (parede atingida pela luz de emergência), ou dar a ele um recorte de névoa ou de contraluz, de modo que seja lido como silhueta, mais escuro que o fundo, e o fundo não seja preto.

**G3. Pó do extintor invisível na boca e em "contas".**
- **O que está errado:**
  - de lado e de frente, não sai nada visível da boca durante o jato (`ext_mouth_sheet.png`);
  - girando, a nuvem vira bolinhas brancas separadas (`crop_turn_4.6.png`);
  - a cor lilás sob luz laranja parece feixe de luz (`crop_down_4.6.png`).
- **Correção:** `extinguisher.gd`, `_make_jet()` e `_emitter()`.
  - Tamanho inicial do jato ≥ 3–4 cm, não 6 mm.
  - Quads alongados pela velocidade (`BILLBOARD_PARTICLES` com `particle_flag_align_y` e escala Y pela velocidade).
  - Mais partículas e vida mais curta no jato.
  - Albedo branco neutro, sem o tom azul.

**G4. Quadro de sinais: o texto do cartão vazio ainda vaza, em PT e em EN.**
- **Onde:** é a primeira coisa vista no quadro no capítulo 2.
- **Evidência:** `board_pt_4.5.png`, `board_en_4.5.png`.
- **Correção:** `scripts/station/signal_board.gd`, linhas 135–139.
  - O `Label` já foi adicionado ao pai dentro de `_ink_label()`, e o `size` dado depois não está valendo (provavelmente redimensionado de novo na troca de tradução). Use `custom_minimum_size = Vector2(704, 0)` e `autowrap_mode` **antes** do `add_child`, ou crie o label sem `_ink_label`.
  - Ponha `clip_contents = true` no papel (`_empty`).
  - Confira com `dev/text_audit.tscn` nas duas línguas.

**G5. A luz da lanterna não sai da lanterna.**
- **Onde:** qualquer cena com a lanterna acesa, olhando para baixo.
- **O que está errado:** a lanterna na mão aponta para a direita e para cima, com a lente branca virada para a câmera, mas o facho ilumina o chão no centro da tela. O `SpotLight3D` está preso à câmera em (0,18; -0,12; 0) e não à lente (`scripts/station/player.gd:86-96`).
- **Evidência:** `body_down_4.5.png`.
- **Correção:** prender o spot ao nó da lente da lanterna no `PlayerBody`, ou girar a pose da mão para que a lente aponte para onde a câmera olha.

### MÉDIO

**M1. Hellem bebendo: o braço fica todo esticado para o lado.**
- **Onde:** de 2 a 3 s e de 8 a 10 s do clipe.
- **Evidência:** `mug_front_sheet.png`.
- **Correção:** `mara_actor.gd`, `DRINKS` e `_hold_mug`: IK trazendo a caneca para perto do corpo fora do gole, ou outro clipe Meshy.

**M2. Pé de apoio da Hellem desliza.**
- **Medida:** 0,18 m/s na mediana e ~1 m/s no p90 durante a caminhada.
- **Evidência:** `scratchpad/r2/hwalk.log`.
- **Correção:** `mara_actor.gd`: velocidade de deslocamento igual à passada do clipe (medir a passada no `z/walk` e ajustar a velocidade ou o `speed_scale`), ou foot-lock.

**M3. Carregador da lanterna com cara de placeholder.**
- **O que está errado:** duas caixas pretas sem textura e um LED quadrado. A lanterna parada nele é um cilindro preto sem material, com a lente preta. Destoa dos modelos Meshy em volta.
- **Evidência:** `charger.png`.
- **Correção:** um modelo Meshy de carregador de parede ou de bancada (`scripts/station/torch_charger.gd`) e o material da lanterna igual ao da mão.

**M4. Apagão na sala principal ainda é preto puro em metade da tela.**
- **Onde:** olhando para o lado das estantes e do arquivo.
- **Evidência:** `mind_sheet.png`, quadros 1, 2, 4, 5.
- **Correção:** `station.gd`, linhas ~2209–2218. Mais uma caixa de emergência nessa parede, ou subir o ambiente mínimo só ali (com `ReflectionProbe`/`LightmapGI` local).

**M5. Sombra do painel em chamas: retângulo preto duro na parede.**
- **O que está errado:** a sombra cobre o fundo do painel e do armário vizinho. Os interruptores fazem sombras pretas recortadas em forma de estrela.
- **Evidência:** `ext_fp_2.8.png`, `crop_fp_sheet.png`.
- **Correção:** `panel_fire_view.gd`. Aumentar `light_size` (sombra suave), `shadow_bias`/`normal_bias` e afastar a luz para dentro do volume das chamas.

**M6. Câmera do robô perde a ação ao girar a válvula.**
- **Onde:** por volta dos 6 s, o volante sai do quadro pela esquerda e a imagem fica na parede (aos 8 s, só a parede escrita "V-3").
- **Evidência:** `crop_valve_strip.png`, `valve_sheet.png`.
- **Dono:** sessão do robô e túnel (`robot_console.gd`, `robot_body.gd`).
- **Correção:** durante o `work`, a cabeça-câmera segue o alvo (o volante ou a garra).

### MENOR

**m1. Tela do nome do operador sem painel de fundo.**
- O título e o campo flutuam sobre o menu escurecido, e as letras do menu aparecem atrás de "Quem está no turno esta noite?".
- **Evidência:** `play_name.png`.
- **Correção:** um painel opaco (`main_menu.gd`) ou esconder o menu atrás.

**m2. Dicas de controle sobre o console, sem fundo e com pouco contraste.**
- "clique na tela: aproximar · [Q] sair" no rádio e "W A S D dirigir…" no robô ficam por cima dos interruptores e do teclado do console.
- **Evidência:** `play_resp.png`, `crop_valve_hint.png`.
- **Correção:** a mesma faixa escura das legendas.

**m3. Objetivo quebrando em duas linhas com "03:02." sozinho.**
- **Evidência:** `valve_sheet.png`, `body_down_4.5.png`.
- **Correção:** `objective_hint.gd`: largura maior ou `autowrap` com balanceamento.

**m4. Tubo do bico: furo aberto visível na peça em L.**
- **Evidência:** `crop_coupler_3.8.png`.
- **Correção:** fechar com uma tampa ou esconder sob a mangueira (`extinguisher.gd`, `_couple`).

**m5. "Pegue o extintor." continua na tela com ele já na mão e borrifando.**
- **Evidência:** `ext_fp_4.0.png`.
- **Correção:** `station.gd`, nota do fogo: limpar quando `_take()` acontece.

**m6. Parede de blocos borrada de perto.**
- A textura fica de baixa resolução encostando o rosto.
- **Evidência:** `play_walk.png`, quadros de baixo.

**m7. Logo no começo, a cadeira na frente do rádio impede chegar nele andando reto.**
- Tive de contornar. Visualmente não é um defeito, mas é o primeiro movimento do jogador.
- **Evidência:** `step_5`, em `play_card.png` e `play_start.png`.

## O que olhei e aprovei (com evidência)

- **Menu principal:** composição, tipografia e luz bem resolvidas (`play_menu.png`).
- **Começo da noite 1:**
  - cartela "CAPÍTULO 1 · A PONTE NORTE" (`mind_sheet.png`);
  - primeira vista no rádio, com a parede rachada, a lâmpada e o relógio às 3h (`play_start.png`);
  - giro de 360° pela sala principal (`play_look.png`).
- **Rádio em foco:** telas CRT legíveis; o nome digitado ("Ana") aparece na fala; legenda "HELLEM (rádio)" na faixa de baixo (`play_resp.png`, `play_call.png`).
- **CCTV:** CAM-02, CAM-04 com fogo e CAM-03 na noite 5. OSD legível, granulado e varredura convincentes (`cams_sheet.png`).
- **Operador em 1ª pessoa no console do robô:** luvas fechadas nos dois joysticks (`valve_sheet.png`).
- **Operador olhando para baixo com a lanterna:** botas plantadas e luva fechada em volta da lanterna (`body_down_4.5.png`). O facho não está certo (G5).
- **Hellem sentada:** apoia no assento da cadeira; pés no chão (`sit_wide_4.5.png`).
- **Cenários:** `qa_world` sem nenhum problema em station (291 objetos), bridge (87), yard (21), metro (12) e tunnel (82).
- **Laços da Hellem e legenda do interfone:** aprovados com números (Parte 1, itens 8 e 12).

## Não inspecionado nesta rodada

- Cabine do elevador, poças e reflexos.
- Hellem sentando e levantando.
- Salvar e carregar com o extintor na mão.
- Robô visto de fora: o contato da garra no volante não ficou visível na câmera do robô.
- Cenas das cidades em câmera livre; só vi pelo filtro das câmeras.
- Ruído (`noise_audit`).

## Veredito

**PRONTO PARA LOJA: NÃO**

Há um bloqueador: o fogo do painel, que é o momento-chave do capítulo 1 e não parece fogo. Há também cinco graves:
- extintor sem mãos;
- alucinação que quase nunca aparece e é invisível quando aparece;
- pó invisível na boca e em contas;
- texto vazando do cartão no quadro, em PT e EN;
- luz da lanterna que não sai da lanterna.

O que melhorou desde a R1 e está bom:
- mangueira, café, caminhada e laços da Hellem, legenda do interfone;
- a outra Hellem na CAM-01 e o apagão na sala do painel;
- menu, rádio e CCTV, que estão no nível de um jogo pago.

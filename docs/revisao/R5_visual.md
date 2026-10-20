# Revisão R5: visual e acabamento (17/10/2026)

- **Evidências:** `/Users/allanmatheus/jogo/dev/out/acabamento/r5/` (quadros do Movie Maker a 30 fps, faixas `*_strip_*.png` com 1 quadro a cada 0,1–0,5 s da esquerda para a direita, e recortes `crop_*`). Os AVIs foram apagados.
- **Scripts descartáveis:** `/private/tmp/claude-501/r5vis/`.
  - `torch2.gd` / `torch_up.gd`: lanterna olhando para baixo (−75°) e para cima (+60°), indo e voltando.
  - `fire_angles.gd`, `fire_gap.gd`, `face.gd`, `sideortho.gd`, `soot.gd`: fogo de 8 ângulos, distância à face, vista lateral ortográfica, fuligem (com teste do decalque pintado de vermelho).
  - `r3_fire.gd` (`--ext=fireside|fireclose|none|down|wideL`): apagar o fogo de lado, de perto, em 1ª pessoa, olhando para baixo e de fora.
  - `horn_orbit.gd`: corneta da cópia de fora vista de 8 lados, com a distância cauda–punho.
  - `hwalk2.gd`, `hturn.gd`, `hspots.gd`, `hwalk4.gd`: Hellem saindo e parando.
- **Estado revisado:** a árvore local (igual a `b8be443` nos arquivos do jogo).
- **Atenção para quem for capturar:** uma janela do Godot atrás das outras no Mac para de desenhar, e `get_image()` devolve um quadro velho. Capture sempre com `--write-movie`, que força a renderização de cada quadro.

## Parte 1: itens BLOQUEADOR, GRAVE e MÉDIO da R4

| R4 | Situação | Evidência |
|---|---|---|
| B1 lanterna invertida (tela preta olhando para cima) | **Corrigido para cima.** A +60° o teto fica iluminado, `_looking_down` fica falso e o facho sai da lente (facho·visão 1,00). **Para baixo também melhorou:** a −75° a pose pendurada liga e o facho sai da lente (facho·lente 1,000). **Mas há defeitos novos na transição** (G2 abaixo) e o facho continua fora do eixo da lanterna na pose normal (G3). | `torch_up_strip_3.5.png`, `torch_down_strip_3.8.png`, `torch_down_strip_8.2.png`, logs `rec_torch_up.log`, `rec_torch_down.log` |
| G1 fogo não parece fogo | **Não corrigido. Medi errado na R4.** As línguas ficam a **~27 cm** da face real do painel, flutuando no ar (G1 abaixo). A R4 e o `fire_gap.gd` mediram contra a caixa de colisão (z 0,34), não contra a malha (face em z 0,12). | `fire_sideortho_r.png`, `fire_sideortho_l.png`, `fireang_90_20_120.png`, `crop_fire70.png` |
| Fuligem | **Não aparece.** O decalque está ligado (alfa 1,0, visível), mas a face do painel fica fora da profundidade dele. Pintado de vermelho, ele só cobre a alavanca e as pontas dos interruptores. | `soot_pair.png`, `crop_soot_pair.png`, `soot_red.png` |
| G2 pó em bolinhas | **Não corrigido.** De lado, a nuvem ainda é um monte de bolas redondas separadas. A ponta do jato visto de fora parece um colar de pérolas. | `crop_powder_side_4.5.png`, `crop_powder_side_6.5.png`, `down_strip_2.8.png` (3ª e 4ª linhas), `wideL_strip_2.9.png` |
| G3 mangueira entra pela luva e o tubo da corneta fica aberto | **Não corrigido.** A cauda agora fica a 0,075 m do centro do punho (medido), mas na imagem esse ponto cai **dentro das costas da luva**. O tubo da corneta sai do lado do mindinho, **oco e sem mangueira**, e a mangueira aparece separada, saindo de trás do braço. | `horn_orb_sheet.png`, `horn_orb_6.png`, `horn_orb_7.png`, `crop_horn_orb7.png`, log `rec_hornorb.log` (`TAILDIST`, `ORB`) |
| G4 Hellem gira 180° deslizando ao sair | **Piorou: agora ela nem sai** (B1 abaixo). Testada com o defeito contornado, a virada no lugar funciona, mas sobra deslizamento no começo do passo (M3). | `hwalk_strip_4.0.png`, `hwalk4_strip_4.0.png`, logs `rec_hwalk.log`, `rec_hwalk4.log` |
| M1 Hellem para e gira deslizando | **Melhorou, mas não acabou.** Ela já chega virada para o painel. Só que o pé esquerdo, no chão (0,10–0,13 m), anda a 0,35–0,5 m/s por cerca de 20 quadros antes de parar. | `hwalk4_strip_19.7.png`, `rec_hwalk4.log` f=598–617 |
| M2 mangueira em ângulo reto (1ª pessoa) | **Não corrigido.** Com 1,3 m, ela ainda dobra em "V" duro ao levantar o bico (3,4 s e 3,7 s) e, no meio, varre a tela inteira na frente da câmera como uma vara reta (3,5–3,6 s). Olhando para baixo, também dobra em 90° na válvula. | `down_strip_3.2.png`, `crop_down_body_5.5.png` |
| M3 corneta = bola preta em 1ª pessoa | **Não corrigido.** | `fp_strip_2.8.png`, `down_strip_3.2.png`, `/Users/allanmatheus/jogo/dev/out/store/screenshot_4_fire.png` |
| M4 extintor nunca aparece em 1ª pessoa | **Corrigido.** Olhando para baixo, o cilindro vermelho aparece na coxa esquerda, com a mangueira até a mão direita. | `crop_down_body_5.5.png` |
| M5 sombra em estrela da alavanca | **Não corrigido.** A sombra continua com bordas duras e pontiagudas. `light_size` 0,6 não resolveu. A vista ortográfica mostra uma lasca de "papel rasgado" na base da alavanca, que provavelmente é a forma que faz a estrela. | `crop_lever_star.png`, `fire_sideortho_l.png` |
| M6 captura da loja do fogo | **Parcial.** A chama agora aparece e a nota certa ("Hold [E] to spray…") está na tela. Mas continuam: as línguas parecendo gotas de cera, a corneta como bola preta e o objetivo "Explore the station…" no meio do incêndio. | `crop_store4_fire.png` |
| m1 nota "Pegue o extintor" com o extintor na mão | **Corrigido.** Ao pegar o extintor, ela vira "Segure [E] para espirrar no fogo". | `fp_strip_2.8.png` |

## Parte 2: defeitos

### BLOQUEADOR

**B1. Hellem não consegue sair de nenhum lugar para outra sala: fica girando no lugar para sempre.**
- **Onde:** qualquer capítulo, sempre que ela vai a outra sala ("home" → "panel", "archive", "cabinet", "exit", "k49", "k49_pull", "vestibule", "gone"; também de "cameras" → "panel"). Testado no m02.
- **Medido:**
  - `hspots.gd`: saindo de "home", ela anda em **1 de 9** destinos (só "cameras", que fica na mesma sala). Nos outros 8, `_gait` fica em 0 por 150 quadros.
  - `hturn.gd`: `rotation.y` = `_yaw_goal` = −1,86 e `_turn_first` = verdadeiro para sempre.
  - `rec_hwalk.log`: `_gait` 0 em 2282 quadros (76 s). Os dois pés pulam 0,25 m num quadro (7,45 e 4,00 m/s) **a cada 28 quadros**, quando o clipe de virar recomeça.
- **Visto:** ela vira de perfil para as costas e **volta de uma vez** para o perfil, sem parar, parada no lugar.
- **Evidência:** `hwalk_strip_4.0.png` (6º quadro: volta instantânea para o perfil); logs `/private/tmp/claude-501/r5vis/rec_hwalk.log` e `rec_hwalk3.log`, saída de `hspots.gd`.
- **Causa:**
  - `_start_walk` começa o caminho com `global_position`, e `LEGS[_at][0]` é a própria posição do lugar. Por isso `_path[1] == _path[0]`. Exemplo: `[(1.9,0,-4.0), (1.9,0,-4.0), (2.0,0,-3.2)…]`.
  - Em `_walk`, `to0 = _path[_leg+1] - global_position` é zero. Então `_face(to0)` não faz nada (comprimento < 0,01), enquanto `off = angle_difference(rotation.y, atan2(0,0))` = 1,86 > `TURN_FIRST`.
  - O ramo do giro faz `return` antes de avançar `_leg`, e nunca sai.
- **Dono:** Hellem, `scripts/station/mara_actor.gd` (`_start_walk` e `_walk`).
- **Correção:**
  - em `_start_walk`, não acrescentar um ponto a menos de 5 cm do último (ou pular `LEGS[_at][0]`);
  - em `_walk`, antes do teste do giro, avançar `_leg` enquanto `_path[_leg+1]` estiver a menos de 5 cm;
  - criar um teste GUT que chama `_start_walk` de cada lugar para cada lugar e exige `_gait > 0` em menos de 2 s.

### GRAVE

**G1. O fogo flutua ~27 cm na frente do painel, e a fuligem não pega no painel.**
- **Medido:**
  - `face.gd`: a face da malha `Body` do painel fica em z ≈ 0,12 no espaço do console (pico de 8692 vértices).
  - `PanelFireView` está em z 0,30, e as línguas em z 0,39.
  - Na vista lateral ortográfica (1,4 m = 720 px), a chama fica a ~145 px (~0,28 m) da face.
- **Visto:**
  - de lado, uma chama fina de pé no ar, solta, entre o painel e o gerador;
  - a 70°, as línguas passam da silhueta do painel e aparecem contra o tambor ao fundo;
  - de frente, gotas laranja com fundo redondo, como cera derretida, sem base queimando.
- **Fuligem:** o decalque (z 0,35 ± 0,15, isto é, 0,20–0,50) não chega na face (0,12). Pintado de vermelho, só pinta a alavanca e as pontas dos interruptores. Depois do fogo, o painel fica limpo.
- **Evidência:** `fire_sideortho_r.png`, `fire_sideortho_l.png`, `fireang_90_20_120.png`, `crop_fire70.png`, `crop_store4_fire.png`, `soot_pair.png`, `crop_soot_pair.png`, `soot_red.png`.
- **Dono:** fogo e estação, `scripts/station/station.gd` (`_fire_view.position`) e `scripts/station/panel_fire_view.gd` (`_ready`).
- **Correção:**
  - `_fire_view.position.z` de 0,30 para ~0,12 (ou calcular pela AABB da malha `Body`, não pela colisão), com a raiz das línguas em z ≈ 0,02;
  - decalque com `size.y` ≥ 0,5, centrado na face;
  - corrigir também o `fire_gap.gd`/teste, que mede contra a colisão;
  - para não parecer cera: textura de língua com a base mais larga e quente, a ponta rasgada, e um brilho de brasa no pé das chamas.

**G2. Olhar para baixo e voltar apaga a tela por ~0,8 s, com dois cliques do interruptor sem o jogador apertar nada.**
- **Onde:** qualquer lugar escuro com a lanterna acesa. Ao voltar de −75° para a frente (8,5–9,3 s); ao descer (4,3–4,6 s), ~0,3 s escuro.
- **Medido:** em t=9,0–9,2, `beamvis` = falso e `light_ready` = falso. O código toca `click` sempre que `beam != flashlight.visible`, então soam dois cliques (apaga e acende).
- **Visto:** 7–8 quadros quase pretos (só a fumaça vermelha ao fundo) antes do painel do rádio aparecer de novo.
- **Evidência:** `torch_down_strip_8.2.png` (quadros 5–11), `torch_down_strip_3.8.png` (quadros 6–8), `torch_down_return_sheet.png`, log `rec_torch_down.log`.
- **Dono:** operador, `scripts/station/player.gd` (`_hold_flashlight` / `beam`) e `player_body.gd` (`light_ready`).
- **Correção:**
  - durante a troca entre pose pendurada e pose erguida, manter o facho ligado, saindo de `body.lens()` (o facho segue a mão);
  - não tocar o clique quando a mudança de `visible` não vem do jogador (o clique só no `light_on` mudar).

**G3. Na pose normal, a lente da lanterna aponta para cima e para o lado, mas o facho sai reto para a frente.**
- **Medido:** facho·lente = 0,19–0,20 (cerca de 78° de diferença) sempre que ele olha para a frente; −0,47 a −45°.
- **Visto:** o disco aceso da lente fica de face para a câmera, como um copo virado para cima, na ponta da lanterna deitada. O facho que ilumina a parede não sai dele.
- **Evidência:** `crop_torch_lensface_4.1.png`, `torch_down_strip_3.8.png` (quadros 1–4).
- **Dono:** operador, `scripts/station/player_body.gd` (pose/`lens()`) e `player.gd` (`_beam_from` usa só a origem da lente).
- **Correção:**
  - girar a lanterna na mão (ou o clipe) para que o −Z da lente fique a ≤ 10° do olhar;
  - ou usar a base de `body.lens()` também em `_beam_from`, e corrigir a pose até o facho cair onde a mira olha;
  - testar com facho·lente > 0,95 em `test_flashlight_look.gd`.

**G4. O pó do extintor ainda são "bolinhas de algodão".** É o G2 da R4, sem mudança. Correção como na R4, em `scripts/station/extinguisher.gd` (`_emitter`, `_puff_texture`): borda gaussiana até 0, partículas alongadas pela velocidade, menores e mais numerosas no jato. Evidência: `crop_powder_side_4.5.png`, `crop_powder_side_6.5.png`, `down_strip_2.8.png`.

**G5. A mangueira (cópia de fora) não chega na corneta, e o tubo da corneta fica oco.**
- **Onde:** extintor na mão, câmera de fora perto da mão direita.
- **Visto:** o tubo traseiro da corneta sai pelo lado do mindinho, aberto e vazio. O ponto `tail` (para onde a mangueira vai) fica nas costas da luva, a ~170 px do tubo na imagem. A mangueira aparece saindo de trás do antebraço.
- **Evidência:** `horn_orb_6.png`, `horn_orb_7.png`, `crop_horn_orb7.png`; log `ORB 7 tail=(913,470)` contra o tubo visível em ~(750,525).
- **Dono:** `scripts/station/extinguisher.gd` (`_place_nozzles`, cópia de fora: `dir = -fist.basis.z`).
- **Correção:** alinhar o eixo da corneta com o tubo que aparece (o modelo está inclinado em relação ao nó) ou recalcular `tail` a partir da ponta real do tubo na malha; prender a mangueira ali e fechar a boca do tubo com a luva de latão (`_couple`).

### MÉDIO

- **M1. A mangueira em 1ª pessoa dobra em "V" e varre a tela ao levantar o bico** (M2 da R4).
  - **Evidência:** `down_strip_3.2.png` (quadros 3–6), `crop_down_body_5.5.png` (90° na válvula).
  - **Arquivo:** `extinguisher.gd`, `_step_hose` e `_tube`.
  - **Correção:** limitar a curvatura dos 3 primeiros e últimos segmentos, suavizar com Catmull-Rom e amortecer a corda (mais iterações).
- **M2. A corneta em 1ª pessoa é uma bola preta** (M3 da R4).
  - **Evidência:** `fp_strip_2.8.png`, `crop_store4_fire.png`.
  - **Arquivo:** `extinguisher.gd`, `_place_nozzles`.
  - **Correção:** mostrar de perfil (uns 25° para fora) e dar a ela a luz de preenchimento da mão.
- **M3. Hellem desliza o pé no começo e no fim do passo**, medido com o B1 contornado.
  - **Começo:** pé direito no chão (0,115–0,13 m) a 1,1 m/s por ~10 quadros (f=145–155) na troca do giro para a caminhada.
  - **Fim:** pé esquerdo a 0,35–0,5 m/s por ~20 quadros (f=598–617).
  - **Evidência:** `rec_hwalk4.log`, `hwalk4_strip_4.0.png`, `hwalk4_strip_19.7.png`.
  - **Arquivo:** `mara_actor.gd`, `_walk` (`GAIT_UP`/`GAIT_DOWN` e o ritmo do clipe).
  - **Correção:** casar o `speed_scale` da caminhada com a velocidade real enquanto `_gait` < 1 e no trecho final, ou travar o pé de apoio (IK de pé).
- **M4. Sombra em estrela da alavanca** (M5 da R4).
  - **Evidência:** `crop_lever_star.png`.
  - **Arquivo:** o modelo da alavanca (lasca na base) em `data/asset_fixes.json` (`drop_islands`) ou `power_console.gd`.
- **M5. Screenshot 5 da loja: texto cortado no CRT.**
  - A linha de cima do registro ("the radio. At four-twelve…") aparece cortada pela metade, colada no "SIG ……". Parece bug de interface.
  - **Evidência:** `crop_store5_overlap.png`.
  - **Arquivo:** `scripts/station/radio_console.gd` (recorte do log).
  - **Correção:** recortar por linha inteira ou refazer a captura.
- **M6. Screenshot 4 da loja: o fogo parece cera escorrendo** (G1), a corneta é uma bola preta e o objetivo "Explore the station…" aparece no incêndio.
  - **Evidência:** `crop_store4_fire.png`.
  - **Correção:** refazer depois do G1, sem o objetivo antigo.
- **M7. Screenshot 2 da loja:**
  - a Hellem está com os braços duros, punhos fechados, afastados do corpo, cabeça baixa;
  - o aviso "[E] Talk to Hellem" fica em cima do ombro dela;
  - o quadro ao fundo está vazio ("No signals yet").
  - **Evidência:** `crop_store2_hellem.png`.
  - **Correção:** escolher um quadro com uma pose do Meshy com intenção (ouvindo, bebendo), sem o aviso de interação.

### MENOR

- **m1.** "Segure [E] para **espirrar** no fogo": em PT-BR lê-se "dar um espirro". Use "borrifar" ou "jogar o pó". Arquivo: `data/i18n/ui.csv`, chave `ext.how`. Evidência: `fireclose_strip_3.0.png`.
- **m2.** Assim que o fogo apaga, aparece "DISJUNTOR GERAL DESARMOU — nada a desligar: os relés travam o rearme por 0:15", que é a nota velha do desarme, atrasada. Evidência: `fireside_strip_3.0.png` (quadro 7). Arquivo: `station.gd`, `_note_trip`.
- **m3.** Screenshot 1 da loja: 60% do quadro de cortiça vazio e dois avisos da interface no topo. Screenshot 3: metade esquerda preta. Evidências: `/Users/allanmatheus/jogo/dev/out/store/screenshot_1_board.png` e `screenshot_3_cameras.png`.
- **m4.** Screenshot 2: o capuz do refletor no canto de cima à direita projeta uma sombra preta, chapada e triangular, que parece um polígono solto. Evidência: `crop_store2_lamp.png`.

## O que olhei e aprovei

- **Lanterna olhando para cima** (+60°): teto iluminado, facho da lente, nada preto. Evidência: `torch_up_strip_3.5.png` e `rec_torch_up.log`.
- **Lanterna pendurada olhando para baixo** (−75°): facho·lente 1,000, luz nos pés vinda de baixo da tela, sem lente virada para a câmera. Evidência: `torch_down_strip_3.8.png` (últimos quadros) e `crop_torch_hang_6.5.png`.
- **Extintor visível em 1ª pessoa olhando para baixo.** Evidência: `crop_down_body_5.5.png`.
- **Nota do fogo trocada ao pegar o extintor.** Evidência: `fp_strip_2.8.png`.
- **Fogo apagando com o pó, e a luz caindo em ~0,3 s.** Evidência: `fireclose_strip_3.0.png` e `fireside_strip_3.0.png`.
- **Mangueira fora das pernas nas duas cópias:** 0,123–0,128 m dos ossos durante todo o jato. Pontas presas (end0/end1 ≤ 0,001 m depois de 0,5 s). Comprimento de 1,30–1,36 m (pede 1,3). Evidência: `rec_fireside.log`.
- **Mangueira vista de fora, de longe:** laço caído e suave da coxa até a mão. Evidência: `wideL_strip_2.9.png`.
- **Hellem virando no lugar antes de andar** (com o B1 contornado): vira com o clipe de virar, sem deslizar mais que 0,3 m/s de apoio, e só então anda. Evidência: `hwalk4_strip_4.0.png` (quadros 1–6).
- **Hellem chega já virada para o painel.** Evidência: `hwalk4_strip_19.7.png`.
- **Screenshot 3 (câmeras):** CRTs legíveis e com textura boa. Só o m3. Evidência: `/Users/allanmatheus/jogo/dev/out/store/screenshot_3_cameras.png`.

## Não inspecionado

- Salvar/carregar com o extintor ou com o fogo aceso.
- Robô/garra.
- CCTV em movimento.
- Hellem bebendo e o carregador.
- O resto do jogo depois do B1: com a Hellem presa, qualquer capítulo em que ela precisa ir a outra sala fica quebrado. Não medi o efeito na progressão (é da revisão de mecânica).

## Veredito

Há 1 bloqueador e 5 graves:
- **bloqueador:** a Hellem não sai do lugar e gira para sempre (regressão do giro antes de andar);
- **graves:**
  - fogo flutuando 27 cm na frente do painel e fuligem que não aparece;
  - tela preta com cliques ao olhar para baixo e voltar;
  - lente da lanterna fora do eixo do facho;
  - pó em bolinhas;
  - mangueira que não chega no tubo oco da corneta.

PRONTO PARA LOJA: NÃO

# Revisão R6: visual e acabamento (17/10/2026)

- **Estado revisado:** árvore local, igual a `e3ea8b1` nos arquivos do jogo. Só `console.gd` e `console_arms.gd` têm mudanças locais (de outra sessão: mão encostando antes da peça mexer); não fazem parte desta revisão.
- **Evidências:** `/Users/allanmatheus/jogo/dev/out/acabamento/r6/`. As gravações foram feitas com o Movie Maker a 30 fps e 1920×1080. As faixas `*_strip_<s>.png` mostram 1 quadro a cada 0,1 ou 0,2 s, da esquerda para a direita, a partir do segundo `<s>`. Os AVIs foram apagados.
- **Scripts e logs:** `/private/tmp/claude-501/r6vis/`.
  - `hall2.gd` / `hall3.gd`: Hellem indo e voltando entre 16 pares de lugares.
  - `hwalk6.gd`: casa → painel, com os pés medidos.
  - `torch6.gd`: lanterna para baixo, para cima, giro de 360°, olhadela rápida e andar até a mesa.
  - `lensview.gd`: lente e facho vistos de fora, com eixos desenhados.
  - `fire_angles.gd`, `sideortho.gd`, `soot.gd`: fogo e fuligem.
  - `r3_fire.gd` (`--ext=none|side|rhand|fireclose|wideL|down`): o jato.
  - `horn_orbit.gd`: corneta vista de 8 lados.
  - `nearfist.gd`: malhas junto do punho.

## Parte 1: o que a R5 apontou

| R5 | Situação | Evidência |
|---|---|---|
| **B1** Hellem girando para sempre | **Corrigido.** Ela chegou ao destino nos 16 percursos testados (casa ↔ painel, arquivo, armário, saída, K-49, vestíbulo, câmeras; câmeras → painel e arquivo; k49_pull → painel). Sai em 0,5 a 1,8 s, sempre com `turn_first` falso no fim. A virada antes de andar usa o clipe de virar, e ela chega já de frente para o painel. | log `hall2.log`; `hwalk6_strip_3.9.png` (vira e sai), `hwalk6_strip_19.3.png` (chega e para no painel) |
| **G1** fogo flutuando 27 cm à frente e fuligem que não aparecia | **A posição foi corrigida; a aparência não.** Na vista lateral ortográfica, a chama encosta na face do painel. A fuligem agora aparece depois do fogo: uma mancha escura no meio do painel. Só que o fogo continua sem parecer fogo (G1 abaixo). | `fire_sideortho_r.png`, `soot_trio.png`, `crop_soot_after.png` |
| **G2** tela preta e dois cliques ao olhar para baixo e voltar | **Corrigido.** Num percurso de 21 s (para baixo, para cima, giro de 360°, olhadela rápida, andar até a mesa), o facho não apagou nenhuma vez e não houve clique (`TOGGLE` não aparece no log). Sobra um atraso menor da luz ao voltar (M3 abaixo). | `rec_torch6.log`, `torch6_strip_2.5.png`, `torch6_strip_16.0.png` |
| **G3** lente 78° fora do facho | **Corrigido.** Olhando para a frente, lente·olhar fica em 0,92–0,94 (cerca de 21°); olhando para cima, em 0,97–0,99. De fora, com os eixos desenhados, o eixo da lente (vermelho) e o do facho (verde) saem juntos do disco aceso da lente. | `lensview_sheet.png` (quadros 2, 4, 6 e 8), `crop_torch_fist_1.8.png` |
| **G4** pó em bolinhas | **Corrigido.** O jato agora é um feixe de riscos alongados. De lado e em 1ª pessoa ele parece um jato contínuo, sem o "colar de pérolas". | `crop_side_jet_4.2.png`, `crop_fp_6.4.png`, `crop_wideL_4.6.png` |
| **G5** mangueira longe da corneta e tubo oco | **Melhorou, mas ainda tem defeitos.** A corneta atravessa o punho, e a mangueira entra pela traseira dela com a luva de latão, nos 8 ângulos. Continuam: o canal oco do punho da luva aberto e vazio, a mangueira dobrando num "L" duro logo depois do latão, e o jato saindo do ar acima da corneta (M1 e M2 abaixo). | `horn_orb_sheet.png`, `rhand_4.4.png`, `crop_wideL_gap_4.6.png` |
| M1 mangueira em "V" na 1ª pessoa | Não testei de novo além do `down`. Lá a mangueira aparece em diagonal na tela e não chamou atenção. | `down_strip_3.0.png` |
| M2 corneta como bola preta em 1ª pessoa | **Não corrigido.** | `crop_fp_4.2.png`, `crop_store4_fire.png` |
| M3 pés deslizando no começo e no fim do passo | **Não corrigido. Os números são os mesmos da R5.** | `rec_hwalk6.log` |
| M5 texto cortado no CRT (screenshot 5) | **Não corrigido na imagem.** O conserto do `_ensaio_menu` só arrumou a tela da direita. | `crop_store5_overlap.png` |
| M6 screenshot 4 | **Refeita, mas o defeito continua.** O objetivo "Explore the station…" ainda aparece no incêndio e a corneta continua uma bola preta. | `crop_store4_fire.png` |
| M7 screenshot 2 | **Refeita, com outros problemas** (M6 abaixo). | `crop_store2_hellem.png` |
| m1 "espirrar" | **Corrigido:** agora diz "Segure [E] para disparar o pó no fogo · [Q] largar". | `fp_strip_3.0.png` |

## Parte 2: defeitos

### BLOQUEADOR

Nenhum.

### GRAVE

**G1. O fogo do painel não parece fogo.**
- **Onde:** m02 (e qualquer noite com o painel em chamas), na distância normal do jogador, de 1,3 a 2 m. É o momento visual mais forte do capítulo e aparece numa captura da loja.
- **Visto:**
  - de onde o jogador olha, são 4 ou 5 gotas amarelas de ~15 cm, de fundo redondo e bordas lisas, paradas sobre os interruptores, como recortes de papel;
  - de perto (1 m), são colunas âmbar, turvas e translúcidas, que lembram vidro ou fumaça colorida e não chama;
  - não há base em brasa, nem ponta rasgada, nem brilho saindo da face;
  - a luz laranja da sala é o que vende o incêndio, não a chama.
- **Evidência:** `crop_fp_fire_2.0.png`, `fireclose_3.2.png`, `fireang_0_15_130.png`, `fireang_sheet.png`.
- **Dono:** Hellem/operador/estação: `scripts/station/panel_fire_view.gd` (`_ready`, a textura e o shader das línguas, `_set_strength`).
- **Correção:**
  - línguas mais estreitas na ponta e largas na base, com ruído que rasga a borda e sobe (o UV correndo para cima), e o núcleo branco-amarelo mais aditivo;
  - dobrar o número de línguas e variar a altura de 10 a 35 cm;
  - acrescentar um plano de brasa (emissivo vermelho, pulsando) colado na face, na raiz das chamas;
  - faíscas saindo da mesma raiz.

### MÉDIO

**M1. O jato visto de fora nasce no ar, ~20 cm acima e à frente da boca da corneta.**
- **Onde:** extintor disparando, câmera de fora (é o que a CCTV da sala e o trailer veem). Em todos os quadros do jato.
- **Visto:** a boca da corneta e o começo do pó ficam separados por um vão escuro; o pó não sai dela.
- **Evidência:** `crop_wideL_gap_4.6.png` (boca em ~(410,375), jato começando em ~(300,190)), `rhand_4.4.png`, `crop_side_jet_4.2.png`.
- **Causa provável:** `_jet` e `_cloud` ficam presos ao `_mouth` da corneta da 1ª pessoa, que `_frame_arm` desloca até a vista (`_view_shift`). A cópia de fora não tem jato próprio.
- **Dono:** `scripts/station/extinguisher.gd` (`_make_jet`, `_place_nozzles`).
- **Correção:** emitir de um ponto que siga a boca da corneta de fora (`_hoses[1]["mouth"]`), com o jato da 1ª pessoa numa camada que só a câmera do jogador vê; ou dois emissores, um em cada camada.

**M2. A corneta não fica no canal do punho, e a mangueira dobra em "L".**
- **Onde:** extintor na mão, vista de fora (CCTV).
- **Visto:**
  - o canal da luva, onde caberia o cabo da lanterna, fica aberto e oco, de lado em cima do punho (um anel com o fundo preto), enquanto a corneta atravessa o punho em outro ângulo;
  - logo depois da luva de latão, a mangueira faz um cotovelo de 90° exato e desce reta, como um cano.
- **Evidência:** `horn_orb_sheet.png` (quadros 2, 3, 5, 7, 8: o anel oco; quadros 2, 6, 7, 8: o cotovelo), `rhand_4.4.png`.
- **Dono:** `extinguisher.gd` (`_place_nozzles`: alinhar a corneta com o eixo do canal do punho, que é o eixo de `fist()`; `_step_hose`: os segmentos 2 e 3 depois da ponta, com um raio mínimo de curva de ~8 cm).

**M3. Ao voltar de olhar para os pés, a luz fica ~0,4 s nos pés e o meio da tela fica escuro.**
- **Onde:** lanterna acesa, voltando de −75° (5,3–5,6 s do `torch6`). O mesmo acontece na olhadela rápida (16,4–16,8 s).
- **Medido:** facho·olhar 0,80 a −47°; o facho continua pendurado até `_looking_down` desligar.
- **Visto:** 4 quadros com só uma meia-lua de luz na borda de baixo. Não apaga e não dá clique.
- **Evidência:** `torch6_strip_5.3.png` (quadros 1–4).
- **Dono:** operador: `player.gd` (`LOOK_DOWN` e a histerese) e `player_body.gd` (`POSE_BLEND`).
- **Correção:** começar a erguer a lanterna mais cedo (histerese menor na subida) ou levar o facho para a frente enquanto o braço sobe.

**M4. Andando até perto da mesa, a lanterna sai da tela e o facho continua no centro, sem lanterna visível.**
- **Onde:** andar de frente até a mesa do rádio (18,6–19,8 s do `torch6`).
- **Medido:** lente·olhar cai para 0,03–0,10 (a lente aponta para o chão), mas o facho segue reto, saindo da posição da lente.
- **Visto:** cerca de 1 s com a mão fora da tela e o círculo de luz parado no centro. É o "facho do quadril" previsto no código. Em 1ª pessoa passa; de fora, a lanterna aponta para o chão e a luz vai para a frente.
- **Evidência:** `torch6_sheet.png` (quadros 3 e 4), `torch6_strip_18.0.png`, log `T t=18.6..19.6`.
- **Dono:** `player.gd` (`beam ... or body.holding()` e `_beam_from` com a base IDENTITY).
- **Correção:** com `_lit` falso, usar a base de `body.lens()` (o facho cai no chão à frente dos pés) ou baixar o facho junto com a mão.

**M5. Pés da Hellem deslizando no começo e no fim da caminhada** (M3 da R5, igual).
- **Medido:**
  - no começo (f=141–155), o pé direito está no chão (0,115–0,15 m) e anda a 0,7–1,2 m/s;
  - no fim (f=595–623), o pé esquerdo está no chão (0,102–0,14 m) e anda a 0,3–0,55 m/s por ~28 quadros.
- **Evidência:** `rec_hwalk6.log`, `hwalk6_strip_19.3.png`.
- **Dono:** `mara_actor.gd`, `_walk`.
- **Correção:** casar o `speed_scale` do clipe com a velocidade enquanto `_gait` < 1 e no trecho final, ou travar o pé de apoio.

**M6. Screenshots da loja ainda fracas.**
- **2 (Hellem):** ela está colada na borda direita, cortada no ombro. O quadro ao fundo está quase vazio ("No signals yet"), há aberração cromática forte na silhueta e a sala é grande e vazia. Evidência: `crop_store2_hellem.png` e `/Users/allanmatheus/jogo/dev/out/store/screenshot_2_hellem.png`.
- **4 (fogo):**
  - o objetivo "Explore the station. Keep an ear on the radio…" aparece no meio do incêndio;
  - a corneta é uma bola preta na frente da câmera;
  - o fogo é quase todo encoberto pelo pó: sobram uma faixa de chama em cima do painel e uma língua no meio.
  - Evidência: `crop_store4_fire.png`.
- **5 (debate):** a linha de cima do registro ("the radio. At four-twelve I will be here,") continua cortada pela metade, embaixo de "SIG ……". Parece bug. Evidência: `crop_store5_overlap.png`.
- **Dono:** UI/loja (`radio_console.gd`: recorte por linha inteira no log do receptor) e quem gera as capturas.

### MENOR

- **m1. Lente ainda ~21° fora do olhar** (lente·olhar 0,92–0,94 à frente; 0,86–0,87 a −30°). O teste aceita 0,8. De fora, não se nota (`lensview_sheet.png`).
- **m2. Durante a descida da lanterna, por 2 ou 3 quadros, o facho fica 55–68° fora da lente** (t=3,0 e 16,4: facho·lente 0,55 e 0,38). Ele sai da posição da lente, mas na direção do olhar enquanto a mão gira. Evidência: `torch6_strip_2.5.png` (quadros 6–7).
- **m3. A nota velha do disjuntor ("DISJUNTOR GERAL DESARMOU — nada a desligar…") continua aparecendo com o painel ainda pegando fogo e com o extintor na mão** (m2 da R5). Evidência: `horn_orb_sheet.png` (faixa no topo), `fireang_sheet.png`.
- **m4. Screenshot 1 (quadro):** 60% da cortiça vazia e dois avisos da interface no topo. **Screenshot 3:** metade esquerda escura. Iguais à R5.
- **m5. Hellem vira a até ~240°/s nas esquinas do caminho** (`hall3.gd`: 229–248°/s). Não é instantâneo, mas é rápido para quem anda devagar.

## O que olhei e aprovei

- **Hellem sai de qualquer lugar e chega ao destino** (16 percursos): `hall2.log`.
- **Hellem vira no lugar antes de andar e chega de frente para o painel:** `hwalk6_strip_3.9.png`, `hwalk6_strip_19.3.png`.
- **Facho sem apagar e sem clique** para baixo, para cima, no giro de 360° e na olhadela rápida: `rec_torch6.log` (nenhum `TOGGLE`).
- **Facho saindo da lente, na direção dela, olhando para a frente e para cima** (vista de fora com eixos): `lensview_sheet.png`.
- **Lanterna pendurada olhando para os pés** (facho·lente 1,000; luz nos pés vinda de baixo): `torch6_strip_2.5.png` (últimos quadros).
- **Giro de 360° com a lanterna:** lente·olhar estável em 0,92–0,94, sem saltos: `rec_torch6.log` t=10–16.
- **Chama encostada na face do painel:** `fire_sideortho_r.png`.
- **Fuligem visível depois do fogo:** `soot_trio.png`, `crop_soot_after.png`.
- **Fogo apaga com o pó, e a luz cai em ~0,5 s:** `fireclose_strip_3.0.png` (última linha).
- **Jato em riscos, contínuo, saindo da corneta em 1ª pessoa:** `crop_fp_6.4.png`, `fp_strip_3.0.png`.
- **Mangueira presa nas duas pontas (≤ 0,001 m), fora das pernas (0,124 m), com 1,30–1,35 m:** `rec_fp.log`.
- **Mangueira entrando na traseira da corneta com a luva de latão (vista de fora):** `horn_orb_sheet.png`.
- **Nota "Segure [E] para disparar o pó no fogo":** `fp_strip_3.0.png`.
- **Screenshot 3 (câmeras):** CRTs legíveis.

## Não inspecionado

- Salvar/carregar com fogo ou extintor.
- Robô.
- CCTV real mostrando o jato. Inferido pela máscara `others_mask` em `camera_bank.gd`, sem captura pela própria CCTV.
- Hellem bebendo, sentando e no carregador.

## Veredito

Não há bloqueador. Há 1 grave: o fogo do painel não parece fogo (gotas amarelas e translúcidas). Ele aparece num momento central e numa screenshot da loja.

PRONTO PARA LOJA: NÃO

# Revisão R4: visual e acabamento (17/10/2026)

- **Evidências:** `/Users/allanmatheus/jogo/dev/out/acabamento/r4/`. São quadros do Movie Maker a 30 fps e recortes. Os AVIs foram apagados.
- **Scripts descartáveis:** `/private/tmp/claude-501/r4vis/`.
  - `torch2.gd` e `torch_up.gd`: lanterna olhando para baixo e para cima.
  - `dbg2.gd`: a flag `_looking_down`.
  - `r3_fire.gd`: as duas mangueiras contra as pernas e as pontas.
  - `horn_orbit.gd`: corneta de 3ª pessoa vista de 8 lados.
  - `fire_angles.gd` e `fire_gap.gd`: o fogo de 8 ângulos e a distância de cada língua até a face do painel.
  - `hwalk2.gd`: Hellem saindo e parando, com a velocidade dos pés.
  - `mind.gd` e `en.gd`.
- **Estado revisado:** a árvore local (igual a `12d9e7b` nos arquivos do jogo).

## Parte 1: itens GRAVE e MÉDIO da R3

| R3 | Situação | Evidência |
|---|---|---|
| G1a mangueira longe da corneta (vista dos outros) | **Parcial.** Agora há uma mangueira por cópia, e a ponta fica a 0,000 m da traseira da corneta medida no código. Mas, vista de perto, a mangueira entra pelo **punho da luva** e não pelo tubo da corneta. O fundo da corneta continua um tubo sextavado aberto, vazio, saindo do punho. | `horn_orb_sheet.png`, `crop_horn_orb7.png`, `crop_horn_orb3_tail.png` |
| G1b mangueira atravessa a perna | **Corrigido.** A distância medida fica em 0,123–0,125 m dos ossos da perna o tempo todo, nas duas cópias. A mangueira passa por fora da coxa. | log `rec_side.log` (legmin), `crop_wideL_strip.png`, `legs_sheet.png` |
| G2 fogo flutuando, "de papelão" | **Não corrigido.** As raízes estão a 1–4 cm da face (medido). Mas cada língua é um quad só, em billboard Y, com 12–22 cm de largura. De lado, ele gira para a câmera, a metade de dentro some no painel, e a língua fica no ar a mais de 10 cm. De frente, são gotas laranja translúcidas e apagadas sobre um painel estourado em branco. Fuligem não aparece. | `crop_fireang_side.png`, `fireang_0_15_130.png`, `fireang_sheet.png` |
| G3 pó em bolinhas, fogo na frente do pó, feixe lilás | **Parcial.** Em 1ª pessoa, as chamas agora ficam atrás do pó (corrigido). De lado, ainda são **bolinhas de algodão** redondas e separadas. Em 1ª pessoa, ainda é uma faixa lilás. | `crop_fireside_powder_3.9.png`, `fireside_sheet.png`, `crop_fp_overlap_4.3.png`, `down_sheet.png` |
| G4 facho não sai da lente | **Não corrigido, e piorou** (B1 abaixo). | `torch2_sheet.png`, `crop_torch_down_5.0.png`, `torch_up_sheet.png` |
| G5 cartão vazio em EN | **Corrigido.** As duas linhas cabem no papel. | `board_en_4.5.png`, `board_pt_4.5.png` |
| M1 corneta = bola preta (1ª pessoa) | **Não corrigido.** | `crop_fp_strip.png`, `/Users/allanmatheus/jogo/dev/out/store/screenshot_4_fire.png` |
| M2 pó não nasce na boca | **Corrigido.** O pó sai encostado na corneta. | `crop_fp_strip.png` (3,8 s) |
| M3 luz do fogo apaga num quadro | **Corrigido.** A luz cai em cerca de 0,2–0,3 s. | `fire_out_frames.png` |
| M4 vulto aparece e some de uma vez | **Corrigido.** Fade-in visível: fraco a 10,2 s, meio a 10,5 s, inteiro a 10,8 s. | `mind_sheet.png` |
| M5 extintor nunca aparece em 1ª pessoa | **Não corrigido.** Olhando para baixo a −68°, só se vê a mangueira saindo da borda da tela. | `down_sheet.png` |
| M6 Hellem bebendo em pé, braço esticado | Não mexido. Não regravei. | (R3) |
| M7 carregador placeholder | Não mexido. | (R3) |
| M8 sombra em "estrela" da alavanca | **Não corrigido** (`light_size` ainda 0,25). | `crop_lever_star.png` |

## Parte 2: defeitos

### BLOQUEADOR

**B1. A lanterna é abaixada quando ele olha para CIMA, e o facho vira para trás. A tela fica preta.**
- **Onde:** qualquer capítulo, lanterna acesa no escuro, olhando para cima mais de ~46°.
- **Medido** (`torch_up.gd`, inclinação +60°):
  - `_looking_down` = verdadeiro;
  - facho·visão = −0,80 (aponta para trás e para baixo);
  - a lente fica atrás da câmera.
- **Visto:** quadros de 4,8 a 8,4 s totalmente pretos, sem teto, sem nada.
- **Olhando para baixo (−75°):**
  - `_looking_down` continua falso;
  - facho·lente = −0,79;
  - a lente acesa fica virada para a câmera, e a luz cai no centro da tela vinda do nada. É exatamente o G4 da R3.
- **Evidência:** `torch_up_sheet.png` (quadros 3–7 pretos), `torch2_sheet.png`, `crop_torch_down_5.0.png`. Logs `r4vis/rec_torch_up.log`, `rec_torch2.log` e `dbg2.gd` (chamada direta de `_hold_flashlight`: a −75° dá falso, a +60° dá verdadeiro).
- **Causa:** `player.gd:323`, `var steep := -eye.basis.z.y`. É a altura da direção do olhar: positiva olhando para **cima**. O sinal está invertido.
- **Correção:**
  - usar `var steep := eye.basis.z.y` (ou `-(-eye.basis.z).y`, se preferir explícito);
  - criar um teste GUT que põe `head.rotation.x` em −1,2 e +1,0 e confere `_looking_down`;
  - depois, regravar olhando para baixo, para ver se a pose pendurada do Meshy põe a lente para o chão (não pude conferir, porque o ramo nunca liga).

### GRAVE

**G1. Fogo do painel ainda não parece fogo (G2 da R3).**
- **De frente:** gotas laranja translúcidas, pequenas, sobre um painel estourado em branco-amarelo. Não há base queimando nem fuligem visível. A captura da loja `screenshot_4_fire.png` nem mostra chama: só brilho e fumaça.
- **De lado (70–90°):** a língua (quad em billboard Y) gira para a câmera, a metade de dentro é cortada pelo painel e o resto fica no ar, a mais de 10 cm da face.
- **Evidência:** `fireang_0_15_130.png`, `crop_fireang_side.png`, `fireang_sheet.png`, `/Users/allanmatheus/jogo/dev/out/store/screenshot_4_fire.png`.
- **Arquivos:** `panel_fire_view.gd` (`_ready`) e `assets/shaders/flame.gdshader`.
- **Correção:**
  - tirar o billboard Y e usar 2 quads fixos cruzados (paralelo à face e a 90°), com a raiz encostada (`z ≈ 0,04`) e largura ≤ 0,1 m;
  - alfa maior no núcleo (amarelo-branco opaco embaixo);
  - uma fenda/brasa emissiva na caixa;
  - fuligem do decal com alfa inicial 0,6 e mais escura;
  - `light_energy` do fogo menor de perto, para não estourar os mostradores.

**G2. Pó do extintor em "bolinhas de algodão" de lado (G3 da R3).**
- **Onde:** fireside, 3,9–6,9 s. Discos redondos, separados e de borda definida, voando em fila. Em 1ª pessoa, é uma faixa lilás lisa.
- **Evidência:** `crop_fireside_powder_3.9.png`, `fireside_sheet.png`, `fire_out_frames.png`.
- **Arquivo:** `extinguisher.gd`, `_emitter` e `_puff_texture`.
- **Correção:**
  - textura com borda muito mais suave (gaussiana até 0, sem platô);
  - partículas alongadas pela velocidade (`PARTICLE_FLAGS_ALIGN_Y` + escala Y);
  - mais sobreposição (menor e mais numerosa no jato, maior e lenta só na nuvem);
  - albedo neutro ou levemente quente, sem azul.

**G3. A mangueira (vista dos outros) entra pelo punho da luva, e o fundo da corneta fica um tubo aberto.**
- **Onde:** extintor na mão, câmera externa perto da mão direita (CCTV/sombra de perto).
- **Visto:**
  - o tubo sextavado da corneta sai por baixo/lado do punho, oco e sem nada nele;
  - a mangueira some dentro do punho da luva ao lado.
- **Medido:** o ponto `tail` está a 0,057 m do centro do punho, isto é, dentro da mão.
- **Evidência:** `crop_horn_orb7.png`, `crop_horn_orb3_tail.png`, `horn_orb_sheet.png`, `crop_rhand_3.6.png`.
- **Arquivo:** `extinguisher.gd`, `_place_nozzles` (cópia dos outros: `dir = -fist.basis.z` e centro em `fist + dir*NOZZLE_LEN*0,55`).
- **Correção:** deslocar a corneta dos outros para que o tubo traseiro saia do punho pelo lado do mindinho, ao longo do eixo da corneta, e prender a mangueira ali. `tail` precisa ficar fora da luva (≥ 4 cm do centro do punho, na direção −dir, e fora da malha da mão). Ou fechar o tubo com a luva de latão já existente (`_couple`) exatamente sobre o sextavado.

**G4. Hellem gira 180° no lugar com os dois pés deslizando ao começar a andar.**
- **Onde:** capítulo 2, saindo de "home" para o painel. O segundo 4,0–4,5 da gravação são os primeiros 0,5 s da caminhada.
- **Medido:**
  - os dois pés no chão (altura 0,10–0,11 m) andam a 0,6–1,8 m/s horizontalmente durante 15 quadros;
  - no meio da caminhada, o pé de apoio fica em 0,01–0,09 m/s (bom).
- **Visto:** ela passa de perfil para costas em 0,4 s, sem dar passo.
- **Evidência:** `hwalk_start_sheet.png`; log `r4vis/hwalk2.log` (f=121–136).
- **Arquivo:** `mara_actor.gd`, `_walk`/`_face` (YAW_RATE) e `_start_walk`.
- **Correção:**
  - se a primeira perna pede giro > 60°, girar parada com um clipe de virar (Meshy, "turn in place") antes de andar, ou segurar `_gait` em 0 até o giro terminar;
  - com o `_gait` baixo, limitar o giro ao ritmo dos passos.

### MÉDIO

- **M1. Hellem para e gira no lugar com o pé deslizando.**
  - **Onde:** chegando ao painel (20,3–20,8 s). O pé direito, no chão (0,11 m), anda a 0,3–1,0 m/s por cerca de 12 quadros enquanto ela vira para o painel.
  - **Evidência:** `hwalk_stop_sheet.png`; log `hwalk2.log` (f=609–622).
  - **Arquivo:** `mara_actor.gd`, fim de `_walk` (`_face(SPOTS[_at]["face"])` + `_play("Idle")`).
  - **Correção:** virar para a direção final durante a última perna (os últimos 0,7 m), não depois de parar.
- **M2. Mangueira de 1ª pessoa dobra em ângulo reto, como cano, ao levantar o extintor.**
  - **Onde:** 3,45–3,6 s. A luva de latão fica em cima dos nós dos dedos.
  - **Evidência:** `down_kink_strip.png`, `crop_down_3.6.png`.
  - **Arquivo:** `extinguisher.gd`, `_step_hose`. Os pontos 1 e N−2 são fixados nos eixos com o segmento cheio; quando a mão anda rápido, a corda (esticada a 1,10–1,28 m, contra 0,95 m de `ROPE_LEN`) fica reta.
  - **Correção:**
    - `ROPE_LEN` de cerca de 1,15 m;
    - mais iterações ou um limite de curvatura entre os 3 primeiros/últimos segmentos;
    - suavizar o tubo (Catmull-Rom) em `_tube`.
- **M3. Corneta em 1ª pessoa é uma bola preta (M1 da R3).**
  - **Evidência:** `crop_fp_strip.png`.
  - **Arquivo:** `extinguisher.gd`, `_place_nozzles`.
  - **Correção:** mostrar a corneta de perfil (girar uns 25° para fora) e dar a ela a luz de preenchimento da mão.
- **M4. Extintor nunca visível em 1ª pessoa (M5 da R3).**
  - **Evidência:** `down_sheet.png`.
  - **Arquivo:** `player_body.gd`.
- **M5. Sombra em estrela da alavanca sob o fogo (M8 da R3).**
  - **Evidência:** `crop_lever_star.png`.
  - **Arquivo:** `panel_fire_view.gd`.
  - **Correção:** `_light.light_size` ≥ 0,6 e `shadow_blur` 3.
- **M6. Captura da loja do fogo** (`/Users/allanmatheus/jogo/dev/out/store/screenshot_4_fire.png`).
  - **Problemas:**
    - sem chama visível;
    - legenda "Get the extinguisher." com o extintor já na mão;
    - objetivo "Explore the station…" no meio do incêndio;
    - corneta como bola preta.
  - **Correção:** refazer depois do G1, sem HUD ou com a nota certa.

### MENOR

- **m1.** "Pegue o extintor." continua na tela com o extintor na mão e até depois do fogo apagado (6,2–6,5 s). Evidência: `fp_sheet.png`, `fire_out_frames.png`. Arquivo: `station.gd`, nota do fogo.
- **m2.** O texto do papel do quadro ("Clique num cartão…") é pequeno e claro sobre claro. Evidência: `board_pt_4.5.png`.

## O que olhei e aprovei

- **Mangueira fora das pernas** (G1b da R3), nas duas cópias:
  - medido 0,123–0,125 m dos ossos, de 3,1 a 9,7 s;
  - visto de fora, ela passa pela frente da coxa sem entrar.
  - Evidência: `rec_side.log`, `crop_wideL_strip.png`, `legs_sheet.png`.
- **Pontas da mangueira presas** (end0/end1 ≤ 0,001 m depois de 0,5 s). A exceção é o ponto de entrada na mão (G3). Evidência: `rec_side.log`.
- **Chamas atrás do pó em 1ª pessoa.** Evidência: `crop_fp_overlap_4.3.png`.
- **Pó nascendo na boca da corneta.** Evidência: `crop_fp_strip.png`.
- **Luz do fogo apagando em cerca de 0,3 s.** Evidência: `fire_out_frames.png`.
- **Fogo só apaga com o jato no fogo:** olhando para o chão, ele continua queimando (força 0,99). Evidência: `rec_down.log`.
- **Vulto com fade-in.** Evidência: `mind_sheet.png`.
- **Cartão vazio em EN e PT dentro do papel.** Evidência: `board_en_4.5.png`, `board_pt_4.5.png`.
- **Hellem andando no meio do trajeto:** pé de apoio a 0,01–0,09 m/s. Evidência: `hwalk2.log` (f=139–147, 584–596).
- **Capa principal sem a silhueta**, legível. Evidência: `/Users/allanmatheus/jogo/dev/out/store/main_capsule.png`.

## Não inspecionado

- Salvar/carregar com o extintor.
- Robô/garra.
- CCTV.
- Hellem bebendo (M6) e carregador (M7), que não foram mexidos.
- Pose pendurada da lanterna olhando para baixo, que é inalcançável por causa do B1.

## Veredito

Há 1 bloqueador e 4 graves:
- **bloqueador:** lanterna invertida, tela preta olhando para cima, e o facho ainda fora da lente olhando para baixo;
- **graves:**
  - fogo que não parece fogo;
  - pó em bolinhas;
  - mangueira entrando pela luva com a corneta aberta;
  - Hellem girando no lugar ao sair.

PRONTO PARA LOJA: NÃO

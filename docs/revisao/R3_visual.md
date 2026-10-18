# Revisão R3: visual e acabamento (17/10/2026)

Evidências: `/Users/allanmatheus/jogo/dev/out/acabamento/r3/`. São quadros do Movie Maker (30 fps, saída 1920x1080) e recortes. Os AVIs foram apagados.

Scripts descartáveis: `/private/tmp/claude-501/r3vis/`.
- `r3_fire.gd`: fogo, extintor e câmeras externas; mede a mangueira contra as pernas e a ponta da mangueira contra a corneta.
- `fire_angles.gd`: fogo de 8 ângulos.
- `torch.gd`: lanterna olhando para baixo, com medida do facho contra a lente.
- `mind.gd`: vulto.
- `probe_down.gd`, `charger.gd`, `en.gd`.

**Estado revisado:** a árvore de trabalho. Os arquivos do fogo, do extintor, do player, do quadro, da mente e do carregador são idênticos ao commit `63c368f`.

**Atenção:** o branch local `audio-realista` aponta para `2529907`, e o `63c368f` só existe em `origin/audio-realista`. As correções da R2 estão na árvore como arquivos modificados ou não rastreados, entre eles `mind_effects.gd`, `panel_fire_view.gd`, `flame.gdshader` e `torch_charger.gd`. Um `git checkout` ou `reset` descuidado apaga tudo.

## Parte 1: itens da R2

| R2 | Situação | Evidência |
|---|---|---|
| B1 fogo não parece fogo | **Parcial.** De frente, agora são línguas de chama. Mas são 4 "velas" iguais, translúcidas, lado a lado, sem base que queima. De lado, flutuam no ar longe do painel. De cima, somem. | `crop_fire_motion.png`, `fireang_90_20_120.png`, `fireang_sheet.png` |
| G1 extintor sem mãos | **Parcial.** O cilindro agora fica na mão esquerda (bom) e a corneta no punho direito. Surgiram três quebras novas (G1a, G1b, G1c). | `crop_lhand2_3.2.png`, `crop_rhand_4.0.png`, `crop_legs_5.0.png` |
| G2 vulto | **Corrigido.** Silhueta legível contra a parede iluminada. Sobra o M4 abaixo. | `mind_sheet.png` (10,2 s, 11 s, 13,3 s) |
| G3 pó | **Parcial.** Ainda forma "bolinhas de algodão" separadas. Em 1ª pessoa parece um feixe de luz lilás. O fogo é desenhado na frente da nuvem. | `crop_fireside_powder_4.5.png`, `fp_mouth_strip.png` |
| G4 cartão vazio | **Corrigido em PT. Quebrado em EN:** a 3ª linha ("here.") sai do cartão para a cortiça. | `board_pt_4.5.png`, `board_en_4.5.png` |
| G5 facho da lanterna | **NÃO corrigido.** Medido: o facho segue a câmera (direção·visão = 1,000), enquanto a lente aponta a 138° dele olhando para baixo (direção·lente = −0,74). A lente acesa fica virada para a câmera e a luz cai no centro da tela. | `crop_torch_down_8.5.png`, log em `r3vis/rec_torch.log` |
| M1 braço esticado ao beber (em pé) | **Não corrigido.** A caneca vai para o lado com o braço todo esticado. | `crop_hstand_strip.png` (3º quadro) |
| M3 carregador | **Não corrigido.** São duas caixas lisas; só a tampa tem textura; LED quadrado; nenhuma lanterna visível nele. | `charger_ab.png` |
| M4 apagão na sala principal | **Melhor.** Há paredes legíveis, mas o terço esquerdo da tela ainda fica preto. | `mind_9.5.png` |
| M5 sombra dura do fogo | **Não corrigido.** A alavanca grande ainda faz uma "estrela" preta recortada. | `crop_lever_shadow_0.5.png`, `crop_fireside_1.5.png` |
| m4 furo na corneta | **Piorou na vista externa:** o fundo da corneta é um tubo sextavado aberto, saindo do punho. | `crop_rhand_4.0.png` |
| m5 "Pegue o extintor." com ele na mão | **Não corrigido.** | `fp_sheet.png` (3,8–6,5 s) |

## Parte 2: defeitos (do mais grave ao menos grave)

### GRAVE

**G1a. A mangueira não chega à corneta na vista dos outros (CCTV, sombra, câmera externa).**
- **Onde:** capítulo 1, extintor na mão, durante toda a ação.
- **Medida:** a ponta da mangueira fica a 0,19–0,24 m da traseira da corneta de 3ª pessoa. A luva de latão flutua no ar perto do ombro, e a corneta mostra o tubo aberto sem mangueira.
- **Evidência:** `crop_rhand_4.0.png`; números em `r3vis/rec_fp.log` (`tail_fp-vs-tail_3p`).
- **Arquivo:** `extinguisher.gd`, `_make_hose`, `_step_rope` e `_couple`. A mangueira e as luvas estão na camada 1 (todas as câmeras) e presas a `_tail`, que é filho da corneta de 1ª pessoa, deslocada pelo `_view_shift` do braço.
- **Correção:** fazer duas mangueiras (uma por cópia). A de 1ª pessoa fica na camada 11 e vai até `_tail`; a dos outros fica na camada 12, sai de `_held_others` e vai até a traseira de `_nozzle_others`. Cada uma com suas luvas de latão.

**G1b. A mangueira atravessa a coxa e o joelho esquerdos.**
- **Quando:** logo ao pegar (3,1–3,4 s, quando entra numa perna e sai do outro lado) e depois parada (de 4 s em diante, entra na coxa).
- **Medida:** a menor distância da mangueira ao osso da perna é de 0,034–0,05 m, menor que o raio da coxa.
- **Evidência:** `crop_lhand2_3.2.png`, `lhand2_take_strip.png`, `crop_legs_5.0.png`.
- **Arquivo:** `extinguisher.gd`, `_step_rope`.
- **Correção:** colisão da corda com cápsulas das coxas e canelas (ossos `LeftUpLeg`/`LeftLeg`/`RightUpLeg` do `_shadow_body`), empurrando os pontos para fora a cada iteração. Outra opção é tirar a saída da válvula para fora do corpo (rodar o cilindro 180° para a mangueira sair pelo lado de fora).

**G2. Fogo do painel flutuando e "de papelão" fora da frente.**
- **O que está errado:**
  - aos 70–90°, as línguas ficam no ar, afastadas da face do painel, sem nada queimando embaixo;
  - de cima, somem;
  - de frente, são 4 chamas iguais, espaçadas como velas, translúcidas (os mostradores aparecem através delas);
  - não há fuligem visível no primeiro minuto;
  - a luz estoura o painel em branco de perto.
- **Evidência:** `fireang_90_20_120.png`, `fireang_sheet.png`, `crop_fire_motion.png`, `crop_fireside_1.5.png`.
- **Arquivos:** `panel_fire_view.gd`, `_ready`, e `flame.gdshader`.
- **Correção:**
  - raízes das chamas encostadas no painel (z ≤ 0,04) e saindo de um ponto de queima (decal de brasa e fenda emissiva na caixa);
  - 8–12 línguas de alturas e larguras diferentes, cruzadas em 2 planos (não um quad só em Y-billboard), para continuarem visíveis de cima e de lado;
  - alfa maior no núcleo;
  - fuligem que já começa em 0,3;
  - `light_energy` menor de perto (ou atenuação maior) para não estourar os mostradores.

**G3. Pó do extintor ainda em "bolinhas", fogo desenhado na frente da nuvem e jato que parece feixe de luz.**
- **O que está errado:**
  - de lado, é um amontoado de bolas de algodão;
  - em 1ª pessoa, as chamas aparecem nítidas na frente do pó que passa entre o olho e o fogo (ordem de desenho dos transparentes);
  - no escuro, é um cone liso lilás, como uma lanterna.
- **Evidência:** `crop_fireside_powder_4.5.png`, `fp_mouth_strip.png` (4,2 s e 7,0 s), `crop_down_5.0.png`.
- **Arquivo:** `extinguisher.gd`, `_emitter` e `_puff_texture`.
- **Correção:**
  - textura mais suave e maior sobreposição (menos partículas grandes, mais pequenas e alongadas pela velocidade);
  - `visibility_aabb` justa e `sorting_offset` positivo no pó, ou `render_priority` maior que o das chamas;
  - tirar o tom azulado: emissão neutra e albedo levemente quente.

**G4. Facho da lanterna não sai da lente (G5 da R2).**
- **Evidência:** `crop_torch_down_8.5.png`.
- **Arquivo:** `player.gd`, `_hold_flashlight`, linhas 329–338. O cálculo de `aim` não chega ao `flashlight`: medido, o facho fica sempre igual à visão.
- **Correção:**
  - conferir se `body.holding()` está verdadeiro e se `eye.basis` não tem escala (o `slerp` exige base ortonormal);
  - ou aplicar a direção da lente diretamente em `flashlight.global_basis`;
  - e corrigir a pose: com a lente virada para a câmera, nenhuma fórmula salva (`player_body.gd`, `_arm_hold`/`HandRig.hold_angle_head`, eixo `_lens_dir`).

**G5. Cartão vazio do quadro em EN vaza uma linha.**
- **Evidência:** `board_en_4.5.png`.
- **Arquivo:** `signal_board.gd`, o cartão vazio.
- **Correção:** altura do papel pelo texto (`get_minimum_size` do label depois do autowrap) ou texto EN mais curto ("No signals yet. What you hear or see becomes a card.").

### MÉDIO

- **M1.** Em 1ª pessoa, a corneta é só uma bola preta na frente do punho: a boca alargada não se lê, nem com o fogo na frente. Evidência: `crop_fp_horn_5.0.png`. Arquivo `extinguisher.gd`, `_place_nozzles`: inclinar a corneta para o lado, para mostrar o perfil, e dar a ela um pouco de luz de preenchimento (`_hand_fill` já existe para a lanterna).
- **M2.** O pó em 1ª pessoa não nasce na boca: o fade de distância (0,25–0,7 m) apaga os primeiros 30 cm. Evidência: `fp_mouth_strip.png` (3,8 s, 5,4 s). Arquivo `extinguisher.gd`, `_emitter`: reduzir `distance_fade_min/max` para 0,08–0,2.
- **M3.** A luz do fogo apaga num quadro só quando ele se extingue (de energia 0,6 para 0). A sala passa de laranja a cinza de uma vez. Evidência: `fire_out_frames.png` (do 4º para o 5º quadro). Arquivo `panel_fire_view.gd`, `_set_strength`: fade de ~0,5 s na luz e nas chamas.
- **M4.** O vulto aparece e some instantaneamente dentro do campo de visão (a 12–30° do centro). Evidência: `mind_sheet.png` (9,5 s sem, 10,2 s com). Arquivo `mind_effects.gd`, `_place_figure`/`_vanish`: nascer fora do quadro ou com fade de 0,5–1 s; sumir com fade.
- **M5.** O extintor nunca aparece em 1ª pessoa, nem olhando para baixo no máximo: a mangueira sai da borda de baixo da tela sem dono. Evidência: `down_sheet.png`; `probe_down.gd` (topo do cilindro abaixo da tela a −78°). Arquivo `player_body.gd`: o braço esquerdo da pose ou um deslocamento como o `_frame_arm`.
- **M6.** Hellem bebendo em pé: braço esticado para o lado (M1 da R2). Evidência: `crop_hstand_strip.png`. Arquivo: `mara_actor.gd`.
- **M7.** Carregador da lanterna com cara de placeholder (M3 da R2). Evidência: `charger_ab.png`. Arquivo: `torch_charger.gd`.
- **M8.** Sombra em estrela da alavanca sob o fogo (M5 da R2). Evidência: `crop_lever_shadow_0.5.png`. Arquivo `panel_fire_view.gd`: `light_size` 0,25 não basta; use 0,6 ou mais e `shadow_blur` 3, ou tire a sombra das peças pequenas.

### MENOR

- **m1.** "Pegue o extintor." continua na tela com o extintor na mão. Evidência: `fp_sheet.png`. Arquivo: `station.gd`, nota do fogo.
- **m2.** Fundo da corneta (3ª pessoa) é um tubo sextavado aberto. Evidência: `crop_rhand_4.0.png`. Some se o G1a for corrigido.
- **m3.** Texto do papel do quadro ("Clique num cartão…") pequeno e claro sobre claro. Evidência: `board_pt_4.5.png`.
- **m4.** Apagão na sala principal: o terço esquerdo ainda fica preto puro. Evidência: `mind_9.5.png`.

## O que olhei e aprovei

- **Mão esquerda segurando o cilindro pela alça:** luva fechada no topo da válvula, sem atravessar, e o cilindro pendurado na vertical. Evidência: `crop_lhand2_3.2.png`, `legs_sheet.png`, `crop_wideL_5.0.png`.
- **Corneta presa no punho direito**, acompanhando a mão, na vista externa. Evidência: `rhand_sheet.png`.
- **O fogo apaga com o jato** (5 s de borrifo) e não volta. Evidência: log `r3vis/rec_fp.log`, `fp_sheet.png`.
- **Vulto (G2 da R2):** aparece só contra a parede iluminada e é lido como pessoa. Evidência: `mind_sheet.png`.
- **Cartão vazio em PT dentro do papel.** Evidência: `board_pt_4.5.png`.
- **Hellem sentada:** quadril no assento, pés no chão. Evidência: `hsit_sheet.png`.

## Não inspecionado

- Salvar e carregar com o extintor na mão.
- Robô e garra (M6 da R2).
- CCTV nesta rodada.
- Menu e começo da noite 1 pelo menu (aprovados na R2; o código do menu mudou depois).
- Hellem caminhando.
- Na Hellem sentada bebendo, não deu para ver a caneca de trás.

## Veredito

Há cinco defeitos graves:
- mangueira solta da corneta na vista dos outros;
- mangueira atravessando a perna;
- fogo flutuando e chapado fora da frente;
- pó em bolinhas e atrás do fogo;
- facho que não sai da lente, mais o vazamento do cartão em EN.

PRONTO PARA LOJA: NÃO

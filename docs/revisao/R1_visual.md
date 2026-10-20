# Revisão R1: visual, animação, efeitos e acabamento (17/10/2026)

Evidências em `/Users/allanmatheus/jogo/dev/out/acabamento/r1/`. As gravações foram feitas com o Movie Maker a 30 fps e saíram em 1920x1080. Os AVIs foram apagados; os quadros e recortes ficaram.
Medições: scripts descartáveis no scratchpad (`r1_fire.gd`, `wind.gd`, `r1_hwalk.gd`, `r1_seam.gd`).
Durante a revisão, outra sessão alterou `scripts/station/extinguisher.gd`, por volta do meio da inspeção. Os defeitos do extintor foram confirmados também nas gravações feitas depois dessa mudança.

## Defeitos, do mais grave ao menos grave

### 1. Extintor: o pó não sai do bico (quebra)
- **Onde:** m01, extintor, de 0 a ~1,5 m do bico durante todo o jato (gravação a partir de 3,67 s).
- **O que está errado:** nos primeiros 0,2 s de vida, cada partícula tem alfa perto de 0 (rampa 0 → 0,32 em 18% da vida). A 7–10 m/s, isso já põe a partícula a ~1,6 m do bico. A nuvem segue a mesma regra: alfa 0 nos primeiros 0,47 s, ~1,2 m.
- **Como aparece:** de frente, o pó surge no ar, longe do bico, perto da mira. Com 0,33 s de jato, a vista de fora mostra só uma linha azulada e fraca na parede. É a "fumaça que não sai do lugar certo" que o Allan descreveu.
- **Evidência:** `ext_fp_3.8.png`, `crop_fp_4.0.png`, `crop_far_4.0.png`, `ext_fp_8.0.png` (fiapo branco nascendo na mira), `crop_mouth_ab.png`.
- **Correção:** `extinguisher.gd`, `_emitter()`.
  - Gradiente com alfa alto no instante 0 para o jato; a rampa de entrada fica só na nuvem.
  - Ou um terceiro emissor curto, preso ao bico (`local_coords = true`, vida de 0,15 s), com o cone denso na saída.

### 2. Extintor: a boca da corneta é fechada (quebra)
- **O que está errado:** o modelo `extinguisher_nozzle.glb` (Meshy) tem um disco sólido, arranhado e opaco no lugar da abertura. O pó nasce no centro desse disco: sai "de dentro do modelo".
- **Evidência:** `crop_mouth_ab.png` (antes e durante o jato), `pt_mouth_b_5.0.png`.
- **Correção:** apagar as faces da tampa na importação. Opções:
  - `data/asset_fixes.json`, com um filtro de faces, ou no próprio `_take()`: `_filtered()` mantendo só os triângulos com raio < r_boca*0,9 no plano da boca;
  - ou trocar o modelo.
- Depois disso, recuar o emissor 2–3 cm para dentro do cone.

### 3. Extintor: a mangueira está do avesso (quebra)
- **O que está errado:** em `_tube()`, a ordem dos vértices está invertida em relação às normais. O `SurfaceTool.generate_normals` discorda das normais gravadas em 240 de 240 vértices.
- **Como aparece:** o que se vê é a parede interna do tubo, com a luz calculada para fora. A mangueira, que é preta (0,025), aparece **creme ou bege** sob a luz do fogo, com facetas.
- **Evidência:** `ext_fp_3.2.png` e `ext_fp_4.5.png` (tubo claro), `pt_sheet.png` (canto superior direito: tubo creme e facetado).
  - Script: `scratchpad/wind.gd`.
- **Correção:** `extinguisher.gd:315`. Trocar `[[p00, p10, p11], [p00, p11, p01]]` por `[[p00, p11, p10], [p00, p01, p11]]`. Subir `HOSE_SIDES` para 12; a curva mostra 8 facetas em close.

### 4. Extintor e operador: objetos segurados sem mão (falso)
- **O que está errado:** o corpo do extintor e o bico flutuam na frente da câmera. Na vista de fora, o operador está com os braços soltos ao lado do corpo, as mãos vazias, longe do cilindro e da mangueira.
- **Evidência:** `side_sheet.png`, `pt_sheet.png` (embaixo: tronco com os braços para baixo), `late_sheet.png` (quadro 1: mão pendurada ao lado do bico).
- **Gravidade:** viola "a mão toca o objeto" do ACABAMENTO §2. Qualquer câmera externa (robô, trailer) e a sombra denunciam.
- **Correção:**
  - `player_body.gd`: uma pose Meshy "segurando extintor e bico" (mão direita na alça da válvula, esquerda no bico), com IK de pulso para `_held` e `_nozzle`;
  - `extinguisher.gd`: parentar o corpo e o bico aos ossos das mãos no corpo de 3ª pessoa.

### 5. Fogo do painel: bola de luz e "pipoca" branca (falso)
- **Antes do jato:** o fogo é uma esfera borrada de luz laranja no ar, ~0,5 m à frente do painel. Não tem língua de chama nem ponto de queima no painel.
- **Depois:** vira um amontoado de bolas brancas aditivas, saturadas (parece algodão ou pipoca).
- **Fumaça cortando a malha:** a fumaça é feita de quads de 1,4–2,2 m sem fade de proximidade, e nasce numa caixa que atravessa a frente do painel (`emission_box_extents.z` 0,04 com `position.z` 0,02). A fumaça fica cortada pela malha do painel e da parede.
- **Evidência:** `ext_far_sheet.png` (orbe flutuando, depois coluna branca), `ext_fp_4.5.png`, `turn_sheet.png`.
- **Correção:** `scripts/station/panel_fire_view.gd`, `_particles()`.
  - Textura de chama com flipbook (`particles_anim_*`) e quads menores e alongados.
  - `BLEND_MODE_ADD` com cor que não satura (energia da emissão ≤ 1, alfa mais baixo).
  - Gradiente que vai de amarelo-branco no centro até vermelho-escuro.
  - `proximity_fade_enabled = true` (0,3 m) nos dois materiais.
  - Emissor inteiro à frente da face (z ≥ 0,05).
  - Fumaça escura iluminada mais lenta e de vida mais longa (0,5 s é curto demais para "rolar até o teto").

### 6. Extintor: o pó vira uma fileira de contas e não bate em nada (falso)
- **Contas:** girando o corpo enquanto borrifa, o jato (quads de 6 cm, `local_coords = false`) deixa no ar uma fileira de pontos brancos separados.
- **Sem colisão:** não há `GPUParticlesCollision`. O pó atravessa o painel e a parede em vez de se espalhar na superfície.
- **Evidência:** `turn_sheet.png` (quadros 2 e 4), `ext_down_5.5.png` (jato azulado).
- **Correção:** `_emitter()`.
  - Quads do jato com 15–20 cm alongados (`BILLBOARD_PARTICLES` com escala em Y pela velocidade) e mais partículas.
  - Uma `GPUParticlesCollisionHeightField3D` ou caixas de colisão no painel e na parede (`collision_mode = COLLISION_RIGID`, bounce 0).
  - `proximity_fade` no material.

### 7. Pó e vulto acesos no escuro absoluto (falso)
- **Pó:** é `SHADING_MODE_UNSHADED` (comentário: "pálido mesmo no escuro"). Depois que o disjuntor cai e a sala fica preta, a fumaça branca continua visível, como se tivesse luz própria.
- **Vulto:** a figura de alucinação aparece como um contorno cinza brilhante, recortado no breu total, com cara de efeito de computador e não de pessoa no escuro.
- **Evidência:** `late_sheet.png` (quadros 2 a 4), `fig_12.png`.
- **Correção:**
  - pó com shading `PER_PIXEL` e um mínimo de emissão bem baixo;
  - em `mind_effects.gd`, trocar o material de contorno por uma silhueta mais escura que o fundo, levemente recortada pela névoa, sem rim brilhante.
- Detalhe de história: o vulto usa o modelo do próprio operador. Se for de propósito (o duplo), está ok; se não for, use outro modelo.

### 8. Hellem: o ciclo da caminhada salta 30–40 cm a cada volta (quebra)
- **Onde:** m02, Hellem indo do canto dela ao painel (`reset_breaker`), t = 7,28 s e t = 14,23 s.
- **O que está errado:** o fim do `z/walk` (`pose_he_walk2.res`) não casa com o início.
  - Medido no esqueleto: pé esquerdo 39,5 cm, pé direito 29,5 cm, mão esquerda 20,9 cm, mão direita 38,3 cm.
  - No jogo, os dois pés pulam 0,38 m num único quadro (22–23 m/s) a cada ~6,9 s de caminhada.
  - O mesmo acontece em `z/radio` (quadril 11 cm, cabeça 15 cm, mãos 13–19 cm) e no pé direito de `z/torch_walk` (11,6 cm).
- **Evidência:** `scratchpad/hwalk.log` e as saídas de `scratchpad/r1_seam.gd`.
  - O recorte em vídeo (`pop_strip.png`) ficou escuro demais para mostrar o salto; a prova é numérica.
- **Correção:**
  - Recortar o clipe num ciclo que feche (`dev/extract_clips.gd`: escolher o par de quadros com a pose mais parecida e cortar ali);
  - ou, em `mara_actor.gd`, `_play()`: misturar o fim no começo (cross-fade de 0,2 s na volta).
- O `z/radio` precisa do mesmo tratamento.

### 9. Hellem sentada: a mochila entra no encosto da cadeira (quebra, provável)
- **O que está errado:** em `y/Sit_and_Drink`, vista por trás e à direita, a borda do encosto aparece **na frente** da mochila, na mesma profundidade das costas. A mochila ocupa o volume do encosto.
- **Evidência:** `chairback_9.5.png`, `hdrink_side_sheet.png`.
- **Ressalva:** não foi medido com raio. Confirmar com um script de distância entre o osso Spine2 e o plano do encosto.
- **Correção:** `mara_actor.gd`, `CLIP_OFFSET`. Aumentar o recuo de `y/Sit_and_Drink` para a frente (~+6 cm em z local), ou esconder a mochila nas poses sentadas.

### 10. Hellem bebendo: braço esticado e caneca "de leite" (acabamento)
- **Braço:** no começo do clipe (2,5 s), ela segura a caneca com o braço todo esticado para o lado, numa pose pouco natural para alguém sentado.
- **Dedos:** aos 8 s, os dedos ficam por cima da borda.
- **Conteúdo:** o interior da caneca é um disco branco liso que parece tampa de plástico ou leite, não café.
- **Evidência:** `mug_sheet.png`.
- **Correção:**
  - material do conteúdo da caneca: marrom-escuro, roughness 0,1, levemente côncavo;
  - em `DRINKS`, antecipar a IK do braço para fora do gole (aproximar a caneca do corpo de 2,0 a 3,2 s).

### 11. Quadro de sinais: o texto vaza do cartão (acabamento, visível logo no capítulo 2)
- **O que está errado:** "Nenhum sinal ainda. Tudo o que você ouvir no rádio ou vir nas câmeras vira um ca…" sai do cartão, passa por cima da cortiça e é cortado pelo papel da direita.
- **Evidência:** `ui_board.png`.
- **Correção:** `scripts/station/signal_board.gd:230`, `_ink_label()`. Hoje a função não define largura nem quebra de linha. Acrescentar:
  - `l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART`;
  - `l.size.x = parent.size.x - pos.x * 2`.
- Revise os outros cartões que usam a mesma função, inclusive em EN.

### 12. Legenda "(interfone)" com a Hellem na mesma sala (acabamento)
- **O que está errado:** em m02, ela diz "Tô indo." a ~3 m do operador, visível no mesmo cômodo, e a legenda marca "(interfone)".
- **Evidência:** `hh_sheet.png`.
- **Correção:** `scripts/ui/subtitles.gd:147`. Aumentar o raio de `mara_near` (ou usar "mesma sala" em vez de distância).

### 13. Ambientes no escuro total (acabamento e risco de loja)
- **O que está errado:** com as luzes cortadas (disjuntor caído, `lights` desligado), 95% da tela fica preta pura. Não se vê o extintor na mão, as paredes nem o chão. O efeito de ar ruim (vinheta e desfoque) fica invisível nessas condições.
- **Evidência:** `late_sheet.png`, `air_cmp.png` (realçado: mesmo assim, preto).
- **Risco:** nas capturas da Steam e nos primeiros minutos isso parece tela quebrada.
- **Correção:**
  - um nível mínimo de luz ambiente ou de luz de emergência (`station.gd`, environment quando `lights` está desligado);
  - um traço de silhueta pela luz do monitor CRT;
  - um teste do efeito de ar ruim com luz ligada.

## O que olhei e aprovei (com evidência)

- **Mangueira contra o corpo do extintor:** folga mínima de 0,6–1,2 mm entre o tubo e o cilindro (não atravessa).
  - Ponto da saída da válvula a 8,3 mm do vértice mais próximo do corpo.
  - Ponta da mangueira entrando no bico no eixo dele (raio traseiro 15 mm = raio da mangueira 14,8 mm).
  - Medido em `r1_fire.gd`; visto em `ext_down_5.5.png`, onde ela parece acoplada nas duas pontas.
  - O que falha nela é só o material e a orientação das faces (defeito 3).
- **Cenário da estação no m02:** `qa_world --target=station --mission=m02 --nomerge` deu **0 problemas em 295 objetos**.
- **Operador em 1ª pessoa olhando para baixo:** botas e luvas aparecem sob a câmera, parado e andando (`od.png`).
- **Arranque e parada do operador:** aceleração 0 → 1,1 → 1,9 → 2,4 m/s em quadros seguidos (ACCEL 10, DECEL 7 em `player.gd`).
  - Uma parada seca de 3,0 → 0 foi batida em parede, não falha de desaceleração.
  - Não medi o deslizamento do pé dele (o script do scratchpad não detecta apoio).
- **Loops sem salto:** `z/idle` (≤ 3,7 cm), `z/talk` (≤ 3 cm), `z/torch_idle` (≤ 1,7 cm), `x/Chair_Sit_Idle_F` e `y/Sit_and_Drink` (0 cm). Medido em `r1_seam.gd`.
- **Mão fechando na caneca durante o gole** (4,0 s e 5,0 s): polegar e dedos em volta, sem atravessar (`mug_sheet.png`, quadros 2 e 3).

## Não inspecionado (falta de tempo; precisa de outra rodada)

- Cabine do elevador.
- Poças e reflexos em close.
- Goteira: a gravação de 8 quadros não pegou nenhuma gota; não tirei conclusão.
- Lanterna da Hellem (pegar da alça).
- Hellem sentando e levantando.
- Operador em 3ª pessoa andando: a câmera atravessou o corpo dele.
- Salvar e carregar com o extintor na mão.
- HUD em outros capítulos e o texto em EN.

## Veredito

**PRONTO PARA LOJA: NÃO.**

A ação principal do capítulo 1 (apagar o fogo do painel) tem defeitos que qualquer jogador vê nos primeiros minutos:
- o pó não sai do bico;
- a boca do bico é fechada;
- a mangueira está do avesso e aparece creme;
- extintor e bico flutuam sem mãos;
- o fogo é uma bola de luz que vira pipoca branca.

Além disso:
- a caminhada da Hellem dá um salto de 30–40 cm nos pés e nas mãos a cada ~6 s;
- o quadro de sinais mostra texto vazando no primeiro contato.

Iluminação geral, materiais da estação e colisão do cenário estão num nível bom. Os personagens e os efeitos ainda não chegam ao padrão do `docs/ACABAMENTO.md`, nem ao nível Lies of P.

# Revisão R8: visual e acabamento do fogo do painel (17/10/2026)

- **Estado revisado:** a árvore local. `panel_fire_view.gd`, `flame_tex.gdshader` e `extinguisher.gd` são iguais aos do commit `a4b6f02` (conferido com `cmp`).
- **Evidências:** `/Users/allanmatheus/jogo/dev/out/acabamento/r8/`. Gravei com o Movie Maker a 30 fps e 1920×1080 e apaguei os AVIs.
- **Scripts e logs:** `/private/tmp/claude-501/r8vis/`.
  - `fire_long.gd`, gravação `flong`, com a câmera do jogador. Fica 3 m de frente; anda até 1,5 m; faz um arco até 45°; passa de lado de +45° a −40°; para a 3 m e olha o teto (de 18 a 26 s); fica a 2 m e 30° (de 30 a 40 s); recua até 3,5 m e olha o teto (de 40 a 52 s); chega a 1,2 m (de 52 a 60 s); usa o extintor a 1,6 m (de 62 a 68 s). O fogo queima 62 s seguidos.
  - `spray_dist.gd` (`sdist`): jato a 2,5, 2,0, 1,6 e 1,2 m, em sequência.
  - `spray_seq.gd` (`sseq`): jato a 1,6, 1,6, 1,2, 2,0 e 1,6 m.
  - `side16w.gd`: pega o extintor já no lugar e espera N s.
    - `fp16` e `fp12`: dispara logo, a 1,6 e a 1,2 m.
    - `fp16w`: espera 10 s e dispara a 1,6 m.
    - `fp16wnt`: igual ao `fp16w`, sem a turbulência do pó.
    - `side16`: vista de fora.
  - `aim.gd`: mede, sem janela, para onde a boca da corneta aponta.
- **HUD:** "CAPÍTULO 1 / A PONTE NORTE" e as falas do Dia três vêm do roteiro da m01 rodando por baixo. Não são defeito.

## O pedido do Allan, item por item

| Pedido | Atende? | Evidência |
|---|---|---|
| Soltar faísca | **Sim, mas em excesso.** Há rajadas que caem e quicam no chão. Só que vêm a cada 0,3–1,2 s, com 48 bastões brancos grossos por rajada: parece confete ou fogos de artifício. | `flong_strip_6.6.png`, `flong_strip_33.0.png`, `flong_57.8.png` |
| Labareda sempre subindo, com a pontinha subindo | **Em parte.** As línguas sobem e tremulam. Mas as "línguas soltas" (`_licks`) são chamas inteiras que voam 0,6–1 m acima do painel e ficam boiando no ar, encostadas na parede. | `crop_lick_float_29.0.png`, `crop_lick_float_64.0.png` |
| Consumir o painel | **Não.** Com 60 s de fogo, a chama continua uma faixa de 15–25 cm numa linha reta, e o painel em volta continua limpo e claro. A fuligem só aparece depois de apagar, no escuro, como uma mancha escura uniforme. | `flong_48.0.png`, `flong_57.8.png`, `crop_after_out_bright_72.5.png` |
| Bastante fumaça preta e grossa | **Não.** É uma nuvem bege-alaranjada de ~1 m sobre o painel. Não chega ao teto, não forma camada e não escurece a sala, nem aos 48 s. | `flong_22.0.png`, `flong_48.0.png`, `flong_b_sheet.png` |
| Parecer fogo de verdade | **A chama em si, sim, de longe.** A imagem fotográfica aditiva resolveu o "papel laranja" da R7: de 1,5 a 3 m, de frente e a 45°, lê como fogo. Mas a base continua cortada numa reta, e as chamas boiando no ar entregam o efeito. | `flong_a_sheet.png`, `flong_strip_6.6.png` |

## Defeitos

### BLOQUEADOR

Nenhum.

### GRAVE

**G1. Chamas soltas boiando no ar, 0,6–1 m acima do painel.**
- **Onde:** o fogo inteiro, em qualquer ângulo; visto a 2 s, 29 s, 64 s etc.
- **Visto:** chamas inteiras, de base larga e ponta, flutuam em fila contra a parede, acima do topo do painel e da fumaça, sem ligação com o fogo. Aparecem até durante o jato do extintor.
- **Evidência:** `crop_lick_float_29.0.png` (cinco chamas soltas na parede), `crop_lick_float_64.0.png`, `flong_a_sheet.png` (quadro 9).
- **Dono:** `panel_fire_view.gd`, `_make_licks`.
- **Correção:**
  - A velocidade (0,6–1,2) com gravidade +1,2 por 0,75 s leva cada uma a ~1 m. Reduzir para 0,3–0,5 m/s, sem gravidade para cima, com vida de 0,3–0,4 s e subida de no máximo 25–35 cm.
  - Usar só a ponta do atlas (a metade de cima de cada quadro, recortada com UV) em vez da chama inteira com base.
  - Encolher até sumir (`scale_curve` de 1 para 0) e apagar por alfa antes de passar do topo da chama principal.

**G2. Fumaça fraca e clara, não a fumaça preta e grossa pedida.**
- **Onde:** de 5 s até 62 s de fogo; da frente, a 3 e a 3,5 m, olhando para o teto.
- **Visto:**
  - uma bolha bege-alaranjada, iluminada pelo fogo, de ~1 m de altura sobre o painel, que some antes de chegar ao teto;
  - o teto continua limpo aos 22 s e aos 48 s, sem a camada que se espalha;
  - nada parecido com as fotos de trem com fumaça preta.
- **Evidência:** `flong_22.0.png`, `flong_48.0.png`, `flong_b_sheet.png` (quadros 1–8).
- **Dono:** `panel_fire_view.gd`, `_particles(false)` e `_thick_smoke`.
- **Correção:**
  - **Cor.** Cor de 0,16–0,22 com sombreamento por pixel, sob a luz laranja do fogo, fica bege. Baixar o albedo para 0,03–0,05, quase preto, e deixar o miolo opaco (alfa 1 em vez de 0,8–0,95).
  - **Altura.** Manter o alfa até ~0,9 da vida e só então apagar. Subir mais rápido (1–1,5 m/s no começo).
  - **Teto.** Para a camada se ver, as partículas que tocam a caixa do teto precisam continuar opacas e crescer, ou um segundo emissor, nascido rente ao teto, precisa escurecer a laje aos poucos.
  - Conferir em captura que, depois de 30 s, a metade de cima da sala fica escura.

**G3. De perto, o pó do extintor ainda vai para cima e para a direita, ao lado do monitor, e não para o fogo; e o fogo apaga mesmo assim** (G2 da R7, com outra causa).
- **Onde:**
  - jato a 1,6 m na `sdist` (13,0–15,3 s) e na `sseq` (8,0–10,3 s e 23 s);
  - jato a 1,6 m na `fp16w`, só 10 s depois de pegar o extintor;
  - jato a 1,6 m na `flong`, 62 s;
  - a 1,2 m, o pó mal aparece.
- **Visto:** sai um penacho cinza da boca rumo ao canto direito de cima, e a chama não recebe pó. Mesmo assim, o fogo apaga ("O fogo apagou"). É efeito sem causa.
- **Mas acontece só às vezes:**
  - a 1,6 e a 1,2 m disparando logo (`fp16`, `fp12`) e na vista de fora (`side16`), o pó entra no lado direito do fogo;
  - a 2,0 e a 2,5 m está certo (`sdist_25_20_16_12_sheet.png`, linhas 1–2).
- **Causa provada.**
  - Não é mais o campo de alturas. Só existem três caixas de colisão, todas certas: o teto em y 3,0, o chão em y 0 e o piso do extintor em y 0.
  - A corneta aponta para o fogo (6,5° de desvio a 1,6 m e 13° a 1,2 m; log de `aim.gd`).
  - A causa é a **turbulência** do `_jet` e do `_cloud`. No Godot, ela mistura a velocidade, a cada quadro, com a direção do campo de ruído, que muda com o tempo. Com influência até 0,3, em poucos quadros o jato inteiro segue um "vento" aleatório.
  - A mesma tomada (`fp16w`, 10 s de espera) sem turbulência (`fp16wnt`) não tem mais o penacho para cima e para a direita, e o pó fica no lado direito do fogo.
- **Evidência:**
  - com o defeito: `crop_jet_1.6m_13.3.png`, `crop_jet_1.6m_13.9.png`, `sdist_25_20_16_12_sheet.png` (linhas 3–4), `sseq_sheet.png`, `fp16w_sheet.png`;
  - a prova: `fp16wnt_sheet.png`;
  - quando funciona: `fp16_strip_2.9.png`, `fp12_strip_2.9.png`, `side16_strip_2.9.png`.
- **Dono:** `scripts/station/extinguisher.gd`, `_make_jet` e `_emitter`.
- **Correção:**
  - tirar a turbulência do `_jet` (`turb` 0);
  - no `_cloud`, usar influência ≤ 0,02, ou só depois de 60% da vida (`turbulence_influence_over_life`);
  - testar a 1,2, 1,6, 2,0 e 2,5 m, com 0 s e com 10 s de espera.

### MÉDIO

- **M1. O fogo não "come" o painel.** Esta parte do pedido não foi atendida.
  - Aos 60 s, a chama tem o mesmo tamanho dos 5 s, e o painel acima dela continua limpo e azul-claro (`flong_48.0.png`, `flong_57.8.png`).
  - A fuligem existe (`_burnt` chega a 1,0 aos 59 s, log `rec_flong.log`), mas só aparece no escuro, depois de apagar, como uma mancha uniforme que engole os mostradores (`crop_after_out_bright_72.5.png`). Não há bolha, tinta queimada nem peça deformando.
  - **Dono:** `panel_fire_view.gd`, `_set_strength`.
  - **Correção:** fazer as chamas subirem e se alargarem com `_burnt` (altura ×1,5–2), para alcançarem os mostradores; dar à fuligem, desde os primeiros segundos, uma borda irregular e mais escura logo acima das chamas, visível com o fogo aceso.
- **M2. A base das chamas é uma linha reta horizontal**, com uma faixa escura embaixo (m3 da R7, ainda).
  - **Evidência:** `flong_strip_6.6.png` e `flong_57.8.png` (todas as línguas começam no mesmo y).
  - **Dono:** `panel_fire_view.gd` (`tongue.position.y`) e `flame_tex.gdshader` (`smoothstep(0.0, 0.06, up)`).
  - **Correção:** variar a raiz em ±5–8 cm e usar um brilho de brasa aditivo, irregular, colado na face.
- **M3. Faíscas demais e com cara de palito.**
  - Vêm rajadas de 48 a cada 0,3–1,2 s, como bastões brancos de 5 cm, iguais e opacos. De perto, parece confete (`flong_57.8.png`, `sdist_strip_17.8.png`).
  - **Dono:** `_make_sparks`.
  - **Correção:** rajadas a cada 2–6 s, de 10–20 faíscas; quads de 2–3 mm de largura; cor branco-amarela que esfria rápido; tamanho que diminui com a vida.
- **Conhecidos da R7, sem mudança e fora da conta:** a corneta continua uma bola preta na mão (todas as tomadas em 1ª pessoa); não reverifiquei os pés da Hellem nem a lanterna.

### MENOR

- **m1.** O aviso "DISJUNTOR GERAL DESARMOU — nada a desligar…" continua aparecendo com o painel em chamas. Evidência: `flong_a_sheet.png` (quadros 3–5).
- **m2.** Depois de apagado, a sala fica um pouco enevoada, mas a fumaça some quase de uma vez quando a luz do fogo apaga (`flong_b_sheet.png`, quadros 10–12). Um fogo de 60 s deveria deixar a sala com fumaça.

## O que olhei e aprovei

- **A chama de 1,5 a 3 m, de frente e a 45°,** agora lê como fogo: núcleo claro, pontas rasgadas, aditiva, sem "papel". Evidência: `flong_a_sheet.png`, `flong_strip_6.6.png`, `crop_lick_float_29.0.png` (a parte de baixo).
- **As faíscas caem e quicam no chão** certo: a caixa do chão fica em y 0. Evidência: `flong_a_sheet.png` (quadros 1–2), `side16_strip_2.9.png`.
- **A caixa do teto** está certa, com o fundo em y 3,0. Evidência: log `rec_flong.log` (`ceiling box y`).
- **O pó a 2,0 e a 2,5 m** chega ao fogo, que apaga. Evidência: `sdist_25_20_16_12_sheet.png` (linhas 1–2).
- **Vista de fora a 1,6 m:** o jato vai da corneta até o painel. Evidência: `side16_strip_2.9.png`.

## Veredito

A chama em si melhorou muito, mas há três graves:
- **G1:** chamas soltas boiando no ar acima do painel;
- **G2:** a fumaça não é a fumaça preta e grossa que o Allan pediu;
- **G3:** de perto, o pó ainda vai para o lado em boa parte das vezes, por causa da turbulência, e o fogo apaga sem ser tocado.

PRONTO PARA LOJA: NÃO

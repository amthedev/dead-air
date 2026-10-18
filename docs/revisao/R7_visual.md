# Revisão R7: visual e acabamento (17/10/2026)

- **Estado revisado:** árvore local. Nos arquivos que importam (`panel_fire_view.gd`, `flame.gdshader`, `extinguisher.gd`, `player.gd`, `player_body.gd`, `mara_actor.gd`, `station.gd`), ela é igual ao commit `8fe9b82`, conferido com `cmp`.
- **Evidências:** `/Users/allanmatheus/jogo/dev/out/acabamento/r7/`. Gravei com o Movie Maker a 30 fps e 1920×1080, e os AVIs foram apagados. As faixas `*_strip_<s>.png` mostram quadros seguidos a partir do segundo `<s>`. As folhas `*_sheet.png` têm 3 colunas.
- **Scripts e logs:** `/private/tmp/claude-501/r7vis/`.
  - `fire_fp.gd`: câmera do próprio jogador. De 0 a 4 s, parado a 3 m de frente; de 4 a 7 s, anda até 1,5 m; de 7 a 10 s, arco até 50°; de 10 a 12 s, passa de lado de +50° a −45°; de 12 a 15 s, chega a 0,8 m; de 15 a 20 s, extintor a 1,6 m.
  - `spray_dist.gd`: jato a 2,5, 2,0, 1,6 e 1,2 m.
  - `spray_nofloor.gd`: o mesmo, sem o `GPUParticlesCollisionHeightField3D`.
  - `hwalk6.gd`, `torch6.gd` e `r3_fire.gd` da R6, rodados de novo.
- **HUD:** onde aparecem "Dia três 03:00" e "CAPÍTULO 1", é o roteiro da m01 rodando por baixo do teste. Não é defeito.

## Parte 1: o fogo do painel (G1 da R6)

**Veredito franco:**
- **Melhorou.** Agora há pontas rasgadas, borda irregular, um núcleo mais claro e as línguas encostadas na face.
- **Um jogador comum reconhece que é fogo,** por contexto: o aviso, a luz laranja na sala, a fumaça e as faíscas.
- **Ainda não parece fogo de painel elétrico, e ainda parece amador.**
  - De frente, de 1,5 a 3 m, o que se vê é um maço de folhas de papel ou de pano laranja-creme pendurado sobre os interruptores.
  - O miolo de cada língua é creme-esverdeado, opaco e fosco, com um contorno laranja de papel queimado.
  - A base de todas as línguas termina numa mesma linha reta no ar, com o painel limpo logo abaixo.
  - Não se vê a faixa de brasa.
  - A chama não é a coisa mais clara da tela: os mostradores ao lado estão tão claros quanto ela.
  - Em movimento, as formas mudam devagar, um balanço de pano, sem o tremular rápido de uma chama.
  - Em ângulo (45°), fica bem melhor e lê como chama.

| Ângulo | O que se vê | Evidência |
|---|---|---|
| 3 m de frente | Cone de folhas laranja-creme sobre os mostradores, sem brilho próprio | `crop_fp3m_2.0.png`, `firefp_main_sheet.png` (quadros 1–3) |
| 1,5 m de frente | Folhas creme com borda queimada; base reta flutuando sobre os interruptores | `crop_fp15_7.0.png`, `crop_fire_root_7.0.png` |
| 45° a 1,5 m | Borda rasgada; a que mais lê como fogo | `crop_fire45_9.5.png`, `firefp_angles_sheet.png` |
| De passagem, de +50° a −45° | Coerente, sem cortes nem quads aparecendo de lado | `firefp_main_sheet.png` (quadros 6–8), `firefp_angles_sheet.png` |
| 0,8 m | Massa translúcida creme-esverdeada e borrada, tipo cera | `full_14.5.png` |
| Animação, 10 quadros/s | Forma quase igual por 0,8 s; balança, não tremula | `firefp_strip_6.8.png` |

## Parte 2: defeitos

### BLOQUEADOR

Nenhum.

### GRAVE

**G1. O fogo do painel ainda parece papel ou pano laranja, não chama** (G1 da R6, que melhorou mas continua).
- **Onde:** qualquer noite com o painel queimando, de frente, de 0,8 a 3 m. Momento central do capítulo 2 e screenshot da loja.
- **Visto:**
  - miolo creme-esverdeado, fosco, sem núcleo branco-amarelo luminoso;
  - contorno laranja como borda de papel queimado;
  - todas as bases cortadas na mesma linha reta, com o painel limpo e sem brasa embaixo;
  - forma quase parada (velocidade 0,8).
- **Evidência:** `crop_fp15_7.0.png`, `crop_fire_root_7.0.png`, `crop_fp3m_2.0.png`, `firefp_strip_6.8.png`, `full_14.5.png`.
- **Dono:** `assets/shaders/flame.gdshader` (`fragment`) e `scripts/station/panel_fire_view.gd` (`_ready`).
- **Correção:**
  - **Cor e brilho.**
    - `ALBEDO * (0.5 + 0.4·heat)` deixa o núcleo cinza-creme. O "creme" vem do `blend_mix` com alpha alto sobre o painel claro, não do AgX.
    - Usar `blend_add`, ou mistura pré-multiplicada, no núcleo, com o miolo ≥ 1,5 em amarelo-laranja e um valor HDR que ganhe dos mostradores.
    - Deixar o `blend_mix` escuro só para a borda vermelha.
  - **Base.** A raiz de todas as línguas está no mesmo y (−0,1 + 0,04·(i%3)), e o `smoothstep(0,0.07,…)` corta reto. A brasa (`ember·0,3`) some.
    - Baixar a raiz para dentro da caixa, de modo que o corte fique atrás dos interruptores.
    - Ou pôr um quad de brasa vermelho pulsante colado na face, de 3–4 cm de altura, com `blend_add`.
  - **Tempo.** `speed` de 0,8–1,1 é lento: chama real tremula a 8–12 Hz. Subir o `t` do `tear` e do `n` para 2,5–3,5 e manter o `sway` lento.

**G2 (novo). De perto do painel, o pó do extintor não chega no fogo: sobe numa coluna cinza ao lado da corneta ou volta para o lado, e mesmo assim o fogo apaga.**
- **Onde:** extintor disparando com o jogador a 1,6 m ou menos do fogo, distância natural de quem chega perto. A 2,0 e 2,5 m está certo.
- **Visto:**
  - a 1,6 m, o jato não sai da boca na direção da mira: uma nuvem cinza sobe em coluna, entre o fogo e o monitor, e não toca a chama;
  - a 1,2 m, o pó estufa para trás e para a direita da corneta;
  - nos dois casos, o fogo enfraquece e apaga (`reaches_fire` é por raio). É efeito sem causa.
- **Evidência:**
  - `crop_jet_up_1.6m_13.6.png` e `sdist_strip_13.0.png` (1,6 m);
  - `crop_jet_1.2m_18.6.png` e `sdist_strip_18.0.png` (1,2 m);
  - `sdist_25_20_16_12_sheet.png` (2,5 m e 2,0 m certos);
  - `firefp_strip_15.8.png` e `full_16.6.png` (1,6 m, na outra gravação).
- **Causa provada:**
  - com o `GPUParticlesCollisionHeightField3D` (`_floor`) removido, o mesmo jato a 1,6 m entra direto no fogo (`nofloor_sheet.png`, quadros 1–2);
  - a direção de emissão está certa: `_mouth` +Z = (0,99, 0,11, −0,05), e as partículas saem por −Z, rumo ao painel (log `rec_spray2.log`);
  - o campo de alturas, visto de cima, trata como sólido tudo o que fica debaixo da geometria alta perto do painel. Ali a boca da corneta já nasce "dentro" e o pó é empurrado para cima.
- **Dono:** `scripts/station/extinguisher.gd`, `_make_jet` (o `_floor`).
- **Correção:**
  - limitar a altura do campo de alturas ao chão (por exemplo, `size.y` ~1 m com o centro em y 0,5, sem seguir a câmera em y);
  - ou trocar por `GPUParticlesCollisionBox3D` e `GPUParticlesCollisionSDF3D` só nas paredes e no chão;
  - testar a 1,2, 1,6, 2,0 e 2,5 m.

### MÉDIO

- **M1. O jato de fora ainda nasce no ar, acima e à frente da boca da corneta** (M1 da R6, igual). A boca fica em ~(405,185) no recorte e o pó começa em ~(350,95). É o que a CCTV e o trailer veem. Evidência: `crop_wideL_gap_4.6.png`, `wideL_sheet.png`. Dono: `extinguisher.gd` (`_make_jet`, `_place_nozzles`).
- **M2. A corneta em 1ª pessoa continua uma bola preta grande na frente da mão** (M2 da R6). Evidência: `full_16.6.png`, `crop_jet_1.2m_18.6.png`.
- **M3. Pés da Hellem deslizando no começo e no fim da caminhada:** números idênticos aos da R6 (f=145: pé direito a 0,137 m de altura, a 1,04 m/s; f=620: pé esquerdo a 0,130 m, a 0,54 m/s). Evidência: `rec_hwalk7.log`. Dono: `mara_actor.gd`, `_walk`.
- **M4/M5 da R6 (a luz da lanterna atrasada ao voltar e o facho sem a lanterna na tela perto da mesa):** não reverifiquei visualmente. O log da lanterna ainda mostra lente·olhar mínimo de 0,02, o mesmo trecho da R6. Evidência: `rec_torch7.log`.

### MENOR

- **m1.** A sombra do fogo sobre a alavanca do painel continua uma estrela preta dura, à direita da chama. Evidência: `crop_fire_root_7.0.png` (canto direito). Dono: `panel_fire_view.gd` (`_light.light_size`/`shadow_blur`).
- **m2.** O aviso "DISJUNTOR GERAL DESARMOU — nada a desligar…" aparece com o painel pegando fogo (m3 da R6). Evidência: `firefp_main_sheet.png` (quadros 4–7).
- **m3.** A brasa da base não se vê em nenhum ângulo testado. Entra no G1, mas fica registrado porque o commit diz que ela existe.

## O que olhei e aprovei

- **Línguas encostadas na face, sem aparecer o quad de lado ao passar de +50° a −45°:** `firefp_angles_sheet.png`, `crop_fire45_9.5.png`.
- **Luz do fogo na sala, faíscas e fumaça subindo:** `firefp_main_sheet.png`.
- **Fogo apagando com o pó a 2,0–2,5 m, com o jato tocando a chama:** `sdist_25_20_16_12_sheet.png` (quadros 1–2), `r6none_strip_3.4.png`.
- **Hellem andando da casa ao painel:** chega e para em f=624, na mesma posição da R6, virando antes de sair. `hwalk7_strip_3.9.png`, `hwalk7_strip_19.3.png`, `rec_hwalk7.log`.
- **Lanterna:** 197 amostras, nenhuma com `beamvis=false` e nenhum `TOGGLE`. A luz fica nos pés ao olhar para baixo. `rec_torch7.log`, `torch7_strip_2.5.png`.
- **Mangueira presa nas duas pontas** (end0 0,001, end1 0,000), fora das pernas (0,124 m), com 1,32–1,34 m, nas duas cópias: `rec_wideL.log` (f=200), `wideL_sheet.png`.

## Não inspecionado

- O aviso `note.claim_waiting` da noite 5.
- Salvar/carregar com fogo.
- A CCTV real mostrando o fogo.
- O robô.

## Veredito

Não há bloqueador. Há dois graves:
- **G1:** o fogo melhorou, mas de frente ainda parece papel laranja.
- **G2 (novo):** de perto, o pó sobe ao lado da corneta em vez de ir para o fogo, e o fogo apaga assim mesmo.

PRONTO PARA LOJA: NÃO

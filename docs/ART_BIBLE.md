# ART BIBLE — DEAD AIR

_Direção de arte. Toda decisão visual (asset do Meshy, material, luz, interface) se confere aqui. Validado no teste de estilo da Fase 0: capturas em `docs/screens/estilo_*.png`._

## 1. A ideia em uma frase

**Equipamento da Guerra Fria, reaproveitado às pressas em 2049, num bunker úmido onde a única luz vem das máquinas.**

A estação RK-7 foi construída nos anos 1960 e reativada em 2049 com remendos:
- consoles de aço pintado, baquelite e válvulas convivem com módulos novos aparafusados por cima;
- os módulos novos são caixas lisas cinza-claro com LEDs brancos frios, sem marca.

Essa mistura conta a história do jogo: alguém trouxe tecnologia nova para dentro de um lugar velho. Os módulos de 2049 são **raros** (no máximo 1 em cada 10 objetos) e ficam ligados ao experimento.

## 2. Retrofuturismo analógico: regras

| Sim | Não |
|---|---|
| Ponteiros, VU meters, mostradores giratórios, telas CRT arredondadas, chaves de alavanca, relés que estalam, fita magnética | Telas planas, touchscreen, hologramas, neon, interfaces "sci-fi" com linhas azuis |
| Formas pesadas, cantos arredondados de chapa dobrada, parafusos aparentes, alças, placas de serviço | Superfícies lisas e brilhantes, plástico injetado colorido |
| Marcas de uso: tinta lascada nas bordas, ferrugem nas juntas, poeira, gordura perto das mãos | Sujeira uniforme, desgaste aleatório sem lógica de uso |
| Etiquetas e estênceis (legíveis só quando feitos por nós no Godot) | Texto gerado por IA: sai ilegível, então peça "no legible text" e aplique decals próprios |

## 3. Paleta

| Papel | Cor (hex) | Onde |
|---|---|---|
| Aço pintado (base) | `#5E6B63` verde-acinzentado | Consoles, armários, portas |
| Pintura de parede (faixa inferior) | `#30403A` | Faixa de 1,2 m nas paredes da estação |
| Concreto | `#6E6E6A` → `#4A4A47` molhado | Paredes, piso, teto |
| Baquelite | `#1C1A17` | Botões, manoplas, fones |
| Fósforo de CRT | `#73FF9E` (verde P1) e `#FFB347` (âmbar P3, terminais de arquivo) | Telas |
| Lâmpada incandescente | `#FFAD66` (≈2700 K) | Luz principal das salas |
| Sódio de emergência | `#FF6B1F` | Corredores, portas, alarmes |
| Módulo 2049 | `#E6F0FF` LED frio | Só no equipamento do experimento |
| Alerta | `#C8281E` | Raro. Falha crítica, perigo real |

**Regra de cor:** cada cena tem uma cor dominante (verde do fósforo ou âmbar da lâmpada) e no máximo um acento (sódio ou LED frio). O vermelho de alerta aparece só quando algo está realmente errado. Se aparece sempre, perde o efeito.

## 4. Luz

**Princípio:** a luz conta a história. Toda luz tem uma fonte visível no quadro ou logo fora dele, como uma lâmpada, uma tela, uma lanterna ou uma luz de emergência. Não existe luz "de preenchimento" invisível.

| Fonte | Godot | Valores do teste de estilo |
|---|---|---|
| Lâmpada com gaiola (principal) | OmniLight3D, sombra ligada, `light_size` 0.05 | cor `#FFAD66`, energia 1.6, alcance 6 m, atenuação 1.4, `volumetric_fog_energy` 1.4 |
| Tela CRT | Material emissivo + OmniLight3D pequena por tela | cor `#73FF9E`, energia 0.18, alcance 1.3 m, **`volumetric_fog_energy` 0** (evita fantasma na neblina com a tremulação) |
| Emergência de sódio | OmniLight3D com sombra + caixa emissiva | `#FF6B1F`, energia 0.8, alcance 3.2 m |
| Lanterna do jogador (Fase 1) | SpotLight3D com sombra, cone de 28° e borda suave | ≈5000 K, energia 2.0, alcance 9 m |
| Ambiente | `ambient_light` quase zero | energia 0.035, cor `#6B8088` |

**Ambiente (WorldEnvironment):**
- tonemapper **AgX**, exposição 1.1;
- SSAO (raio 0.8, intensidade 2.0) e SSIL;
- glow com limiar HDR 0.9 e intensidade 0.55 (só as fontes brilham);
- neblina volumétrica com densidade 0.035, albedo `#D1D6DB`, anisotropia 0.55 e alcance de 24 m;
- ajuste de cor com contraste 1.08 e saturação 0.82.

**Luz global (decidir na Fase 3):**
- **LightmapGI** é a candidata para a estação, porque a estação é estática e o lightmap é barato para o Steam Deck. As luzes que piscam ficam em modo *Static* (só o rebote) e a parte direta continua dinâmica.
- **SDFGI** e **VoxelGI** só se o lightmap não der conta. Medir antes de decidir.

**Contraste:** pelo menos 40% de cada quadro deve ficar próximo do preto. A escuridão é material de jogo: o jogador decide o que iluminar com a energia que tem.

## 5. Materiais

Valores de referência para corrigir materiais do Meshy (veja a seção 9).

| Material | Albedo | Metallic | Roughness | Notas |
|---|---|---|---|---|
| Aço pintado gasto | `#5E6B63` | 0.0 na tinta, 1.0 nas lascas | 0.55–0.7 | O Meshy costuma pôr metallic alto em tudo. **Escalar para ~0.3.** |
| Cromo e alumínio escovado | `#B8B8B8` | 1.0 | 0.25–0.4 | Microfone, chaves, molduras |
| Baquelite | `#1C1A17` | 0.0 | 0.35 | Brilho discreto com marcas de dedo |
| Vidro de CRT | — | 0.0 | 0.05 | Tela é shader próprio (`crt_screen.gdshader`) por cima do modelo |
| Mostrador de ponteiro | `#E8DCC0` amarelado | 0.0 | 0.6 | Retroiluminado de leve na Fase 1 |
| Concreto úmido | `#6E6E6A` | 0.0 | 0.9 seco / 0.25 nas poças | Textura PBR CC0 (ambientCG) na Fase 3; no teste é procedural |
| Borracha e cabo de pano | `#2A2622` / `#B5A27E` | 0.0 | 0.8 | Cabos, vedação de portas |

## 6. Pós-processamento (lente da estação)

Shader de tela cheia: `dev/style_test/post_station.gdshader`. Vai para `scenes/` na Fase 1.
- grão de filme de 4,5%, mais forte nas sombras;
- aberração cromática só nas bordas (0,0018);
- vinheta de 0,38.

**Opção de acessibilidade "reduzir efeitos":** desliga o grão, a aberração e as tremulações rápidas.

## 7. Feeds de câmera da cidade

Shader de referência: `dev/style_test/post_camfeed.gdshader` (captura em `docs/screens/estilo_feed.png`). Regras:
- **Resolução interna** de 640×480, ampliada com pixel duro. Cada SubViewport renderiza nessa resolução; isso economiza GPU e disfarça imperfeições dos modelos.
- **Monocromático** com leve tinta verde-acinzentada. Câmeras de visão noturna têm ganho alto, então o preto vira cinza com ruído.
- **Efeitos de tela:** scanlines, barra de zumbido rolando, ruído por quadro e distorção de barril com moldura preta.
- **Qualidade de sinal** (`signal_quality` de 0 a 1), que vem do sistema de sinais:
  - quanto pior o sinal, mais tremor de linha, ruído e perda de quadro;
  - sinal 0 vira "SEM SINAL" com estática.
- **Carimbo** sempre no canto superior esquerdo: `CAM-01  PONTE NORTE` + `DIA 3  03:14:07`.
  - Canto superior direito: `● REC` ou `▶ ARQ` (gravação) e `SINAL 62%`.
  - **O carimbo é dado do jogo:** o horário que ele mostra vem da fonte, não do relógio da estação. É assim que o jogador percebe um feed congelado ou adiantado.
- **Gravações:** mesmo tratamento, mais o desgaste de fita (dropouts horizontais, cor lavada e "tracking" ajustável no deck).

## 8. Tipografia e interface no mundo

Não há HUD flutuante. A informação aparece em telas, painéis, papéis e lâmpadas da própria estação. As exceções são as legendas e o menu de pausa (veja abaixo).

| Uso | Fonte (licença OFL, baixar na Fase 1) | Por quê |
|---|---|---|
| Terminais CRT | **VT323** ou **IBM Plex Mono** | Monoespaçada, com cara de fósforo |
| Etiquetas e estênceis | **Barlow Condensed** (peso 600) | Condensada e industrial, lembra placa militar |
| Legendas e menus | **IBM Plex Sans** | Legível em 800p (Steam Deck) |

**Regras:**
- Texto na tela CRT com pelo menos 18 px de altura de letra na resolução da SubViewport, para ficar legível em 800p.
- Legendas têm tamanho ajustável (P, M, G, GG), com fundo semitransparente opcional.
- Nenhum texto de interface fica fixo no código: tudo passa por `tr()`.
- **Exceções ao "sem HUD":**
  - legendas (acessibilidade);
  - ponto de mira mínimo (opcional, desligável);
  - menu de pausa, que se apresenta como uma prancheta física quando possível.

## 9. Meshy: prompts e correções

### Prefixo de estilo fixo (todos os text-to-image)

```
Photorealistic game asset concept. 2049 analog retrofuturism: repurposed Cold War military electronics. Grey-green enamel-painted steel with chipped worn edges, scratches, dust and grime, black bakelite knobs, chrome toggle switches, analog needle meters with yellowed faces, rounded CRT glass, stenciled markings with no legible text. Single isolated object, centered, three-quarter view from slightly above, soft even neutral studio lighting, no dramatic shadows, plain light grey background.
```

**Lição do teste:** a lista de equipamentos do prefixo "contamina" objetos simples. O microfone ganhou VU meters e uma mini-CRT. Ficou bom e coerente, mas para **objetos que não são eletrônicos** use o **prefixo curto**:

```
Photorealistic game asset concept. 2049 analog retrofuturism, Cold War era utilitarian design. Worn grey-green enamel paint with chipped edges, dust and grime, no legible text. Single isolated object, centered, three-quarter view from slightly above, soft even neutral studio lighting, plain light grey background.
```

**Estrutura do prompt:** prefixo + `Subject: <objeto, partes principais, material, tamanho aproximado>`. Descreva as formas grandes; detalhes pequenos a IA inventa.

**Personagem (Hellem):** prefixo de personagem na Fase 3, com `pose_mode: a-pose`:

```
Photorealistic game character concept, full body, A-pose. 2049, survivor of an evacuated city: practical layered clothing, worn utility jacket, backpack with a handheld radio, dirt and wear. Neutral expression, plain light grey background, soft even studio lighting.
```

### Regra do Allan (12/10/2026): realista e pensado para animar

- **Todo objeto novo é gerado no modo realista** (`ai_model: latest`, PBR, textura 2k). **Nunca** use o Smart Topology (`meshy-t2`, o modo em que se escolhe o número de polígonos) para objetos visíveis: ele deixa tudo com cara de "massinha de modelar".
- **Antes de gerar, liste as peças que se mexem** (portas, gavetas, alavancas, volantes, pantógrafo...). Elas são separadas por Auto Split `by_parts` + `dev/articulate` (que recupera a textura). Personagens: rigging + animações.

### Polycount por categoria (triângulos)

| Categoria | Alvo | Método |
|---|---|---|
| Herói de perto (console de rádio, banco de câmeras, painel de energia) | 30–40 mil | text-to-image `nano-banana-pro` → image-to-3d `latest`, remesh, 2k (4k só para o console principal) |
| Equipamento grande (gerador, porta blindada, deck de fita) | 15–30 mil | idem, 2k |
| Objeto médio (armário, cadeira, bancada) | 5–15 mil | conceito `nano-banana` → image-to-3d, 2k |
| Objeto pequeno (microfone, caneca, ferramenta) | 1–5 mil | conceito `nano-banana` → image-to-3d `latest` com textura (não `meshy-t2`) |
| Visto só pelas câmeras da cidade (carros, postes, barreiras, bonde) | 8–40 mil | `latest`; o feed é 640×480, mas as cópias impressas e o zoom mostram de perto |
| Hellem | 30–50 mil | receita de personagem (seção 7 do `PROMPT_MESTRE.md`) |
| Peças do robô | 8–15 mil cada | herói, em partes separadas |

### Correções na importação

`data/asset_fixes.json` aplica correções de material por arquivo a cada importação (via `scripts/tools/meshy_post_import.gd`):
- `metallic`: escala o mapa. Use 0.3 para aço pintado.
- `normal_scale`: suaviza o normal map. Use 0.45 quando a chapa parecer amassada.
- `roughness` e `specular` também estão disponíveis.

**Defeitos típicos do Meshy:**
- metallic alto demais na tinta;
- normal map com aspecto de "papel-alumínio amassado" nas chapas planas;
- texto ilegível;
- traseira inventada e lisa.

**Critério de rejeição:** rejeite se a silhueta destoa do conceito, se a escala está errada mesmo com `auto_size` ou se o defeito aparece na distância em que o jogador vai ver o objeto.

## 10. Resultado do teste de estilo (Fase 0)

| Captura | O que mostra |
|---|---|
| `estilo_operador.png` | O console visto da posição do operador, com o microfone na mesa e as CRTs ligadas. |
| `estilo_detalhe.png` | Detalhe do painel: VU meters, mostrador, cabos e microfone. |
| `estilo_sala.png` | A sala inteira: lâmpada com gaiola, sódio na porta, corredor escuro e neblina. |
| `estilo_feed.png` | A mesma sala vista por uma câmera de segurança com o tratamento de feed. |

**O que funcionou:**
- o console é fiel ao conceito e tem escala real (mesa a 0,72 m);
- a luz com fonte visível cria clima;
- o feed de câmera com cara de equipamento real.

**O que falta:**
- concreto de verdade (CC0) no lugar do procedural;
- VU meters retroiluminados;
- decals de etiquetas legíveis;
- o painel do console ainda tem um leve aspecto de chapa amassada de perto. Aceitável a mais de 60 cm. Se incomodar, `retexture` custa 10 créditos.

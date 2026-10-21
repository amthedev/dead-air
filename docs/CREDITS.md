# CREDITS — DEAD AIR

_Registro de toda obra de terceiros e de toda geração por IA usada no jogo. Atualize sempre que entrar um asset novo; é a base da divulgação de IA na Steam e da tela de créditos._

## Geração por IA

| Ferramenta | O que gerou | Licença |
|---|---|---|
| Meshy (plano Pro), API | Modelos 3D e imagens de conceito. A lista por asset está em `assets_src/meshy/ledger.jsonl`. | Uso comercial; os modelos pertencem ao autor (termos do plano Pro). |

## Engine e plugins

| Item | Licença |
|---|---|
| Godot Engine 4.6 | MIT |

## Texturas (CC0)

Fonte: [ambientCG](https://ambientcg.com), licença CC0 1.0 (domínio público). Arquivos em `assets/textures/cc0/`.

| Material | Uso |
|---|---|
| Concrete031 | Paredes da estação |
| Concrete044D | Piso |
| Concrete034 | Teto |
| PaintedPlaster017 | Faixa pintada das paredes (tingida) |
| Metal027 | Tubulação e móveis de aço (tingido) |
| PaintedMetal016 | Molduras de porta com faixa de perigo |
| DiamondPlate008C | Piso da oficina |

## Fontes (SIL Open Font License 1.1)

Arquivos e licenças em `assets/fonts/`.

| Fonte | Uso |
|---|---|
| VT323 (The VT323 Project Authors) | Telas CRT |
| IBM Plex Mono e IBM Plex Sans (IBM Corp.) | Legendas e menus |
| Barlow Condensed (The Barlow Project Authors) | Estênceis e placas |

## Plugins

| Plugin | Licença | Uso |
|---|---|---|
| GUT 9.6.1 | MIT | Só desenvolvimento, fora do build |
| Dialogue Manager 3.10.4 | MIT | Vai no build (autoload) |
| GodotSteam (GDExtension) | MIT | Steam: conquistas, presença, teclado do Deck |
| Steamworks SDK (`steam_api`) | Termos da Valve | Vai junto do build, ao lado do executável |

**No jogo:** a tela **Créditos** do menu principal (`scripts/ui/credits_screen.gd`) mostra os avisos do que vai dentro do build, como as licenças pedem: a licença MIT do Godot e os componentes de terceiros dele (vindos do próprio motor), os textos MIT dos plugins e as fontes com a OFL. Os dados ficam em `data/credits.json`; ao entrar um plugin ou uma fonte no build, edite `tools/build_credits.py` e rode-o.

## Poly Haven (CC0)

Fonte: [polyhaven.com](https://polyhaven.com), licença CC0 1.0.

| Asset | Tipo | Uso |
|---|---|---|
| modular_industrial_pipes_01 | Poly Haven (modelo) | canos do teto |
| modular_airduct_rectangular_01 | Poly Haven (modelo) | dutos de ventilação |
| modular_electric_cables | Poly Haven (modelo) | cabos |
| steel_frame_shelves_01 | Poly Haven (modelo) | estantes do arquivo |
| steel_frame_shelves_02 | Poly Haven (modelo) | estantes |
| cardboard_box_01 | Poly Haven (modelo) | caixas |
| binder_notebook | Poly Haven (modelo) | pastas |
| office_notepads | Poly Haven (modelo) | blocos |
| clipboard | Poly Haven (modelo) | prancheta |
| metal_office_desk | Poly Haven (modelo) | mesa de metal |
| SchoolChair_01 | Poly Haven (modelo) | cadeira |
| metal_tool_chest | Poly Haven (modelo) | armário de ferramentas |
| tool_cart | Poly Haven (modelo) | carrinho de ferramentas |
| bench_vice_01 | Poly Haven (modelo) | morsa |
| industrial_storage_cart | Poly Haven (modelo) | carrinho |
| power_box_01 | Poly Haven (modelo) | caixa de força |
| utility_box_01 | Poly Haven (modelo) | caixa elétrica |
| utility_box_02 | Poly Haven (modelo) | caixa elétrica |
| korean_fire_extinguisher_01 | Poly Haven (modelo) | extintor |
| wall_clock | Poly Haven (modelo) | relógio |
| Barrel_01 | Poly Haven (modelo) | barril |
| old_military_crate | Poly Haven (modelo) | caixote militar |
| metal_jerrycan_green | Poly Haven (modelo) | galão |
| desk_lamp_arm_01 | Poly Haven (modelo) | luminária de mesa |
| old_military_compressor | Poly Haven (modelo) | compressor |
| metal_trash_can | Poly Haven (modelo) | lixeira |
| modular_factory_facade | Poly Haven (modelo) | fachadas da cidade |
| modular_urban_apartments_facade | Poly Haven (modelo) | fachadas da cidade |
| street_lamp_01 | Poly Haven (modelo) | poste de rua |
| concrete_road_barrier | Poly Haven (modelo) | barreira |
| concrete_road_barrier_02 | Poly Haven (modelo) | barreira |
| modular_chainlink_fence | Poly Haven (modelo) | cerca |
| covered_car | Poly Haven (modelo) | carro coberto |
| old_tyre | Poly Haven (modelo) | pneu |
| water_manhole_cover | Poly Haven (modelo) | bueiro |
| security_camera_01 | Poly Haven (modelo) | câmera de segurança |
| modular_electricity_poles | Poly Haven (modelo) | postes de energia |
| preconcrete_wall_001 | Poly Haven (textura) | paredes da estação (concreto pré-moldado) |
| peeling_painted_wall | Poly Haven (textura) | faixa pintada descascando |
| concrete_block_wall | Poly Haven (textura) | paredes da sala de energia |
| concrete_floor_worn_001 | Poly Haven (textura) | piso gasto |
| concrete_floor_painted | Poly Haven (textura) | piso pintado da sala de rádio |
| anti_slip_concrete | Poly Haven (textura) | piso da oficina |
| metal_grate_rusty | Poly Haven (textura) | grelhas de drenagem |
| rebar_reinforced_concrete | Poly Haven (textura) | teto danificado |
| brushed_concrete | Poly Haven (textura) | teto |
| green_metal_rust | Poly Haven (textura) | portas e chapas |
| rusty_painted_metal | Poly Haven (textura) | móveis de aço |
| asphalt_02 | Poly Haven (textura) | asfalto da ponte |
| road_damaged | Poly Haven (textura) | rua do pátio |
| concrete_tiles | Poly Haven (textura) | calçada |
| concrete_wall_003 | Poly Haven (textura) | muros do canal |
| concrete_floor_damaged_01 | Poly Haven (textura) | túnel |
| Television_01 | Poly Haven (modelo) | monitor de reprodução do arquivo |
| television_02 | Poly Haven (modelo) | monitor de reprodução do arquivo |
| worn_metal_rack | Poly Haven (modelo) | Sala K (capítulo 2) |
| vintage_radio_transceiver | Poly Haven (modelo) | Sala K (capítulo 2) |
| caged_hanging_light | Poly Haven (modelo) | Sala K (capítulo 2) |
| cassette_player | Poly Haven (modelo) | Sala K (capítulo 2) |

## Vozes geradas (provisórias)

- **Hellem** (`assets/audio/voice/pt_BR/m*.mara.*.ogg`, 172 falas): geradas localmente com **Chatterbox Multilingual** (Resemble AI, licença MIT) a partir do roteiro `docs/DUBLAGEM.md`, com a voz padrão do modelo (não é a voz de uma pessoa real); emoção ajustada por fala (medo contido por padrão, mais tensa nos sustos, mais apagada na culpa). Substituíveis por dublagem humana: basta gravar por cima com o mesmo nome de arquivo.

## Sons gerados

- `assets/audio/sfx/*.ogg` (31 sons; os 12 mais novos, de 20/10: o Eco, cliques, botões, bipes, lençol, cortiça, maçarico, fita, rangido da porta blindada, ar ruim e vozes no rádio. Os 19 primeiros: passos, fogo, extintor, batidas, ambiente, gerador, ventilação, goteira, dobradiça, metal, baque, arrasto, relé, disjuntor, porta blindada, motor, chiado de rádio, chocalho, cadeira): gerados localmente com **Stable Audio Open 1.0** (Stability AI, Stability AI Community License: uso comercial livre até US$ 1 milhão de receita anual; acima disso, licença paga em stability.ai/license).
- **Teo:** Gustavo (as falas que ele gravou no site de dublagem, 20/10/2026); as demais do Teo, até ele gravá-las, sintetizadas como abaixo.
- **Teo, operador/ENSAIO e voz desconhecida** (85 falas): Chatterbox com o timbre do Allan (gravação de referência feita e autorizada por ele, 16/10/2026).
- **Hellem, 52 falas das noites 1 e 2** (`m01.mara.*`, `m02.mara.*` listadas no estúdio): gravadas por pessoas no estúdio de dublagem (amthedev/dead-air-dublagem) e escolhidas pelo Allan; silêncio das pontas cortado, filtro de 70 Hz e volume igualado. Substituem as versões feitas por IA dessas falas.

## Efeitos (CC0)

- **Fogo filmado** (`assets/textures/fx/fire_flipbook.png`): recorte do flipbook "Large Campfire Loop – No Smoke" (6×6), de [CGHEVEN](https://cgheven.com/assets/large-campfire-loop-no-smoke-flipbooks-6x6-8x8), licença CC0 1.0. Usado no incêndio do painel de energia e no bonde da Rua Aurora. Crédito: CGHEVEN.

## Em memória

O homem que às vezes aparece no escuro da estação, sentado ao rádio ou parado num canto, é uma homenagem do Allan ao pai dele.

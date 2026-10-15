# ASSET LIST — DEAD AIR

_Plano de assets do protótipo (Fase 1) e do vertical slice (Fase 3, Missão 1 com arte final). Os custos seguem a tabela de outubro/2026 do `CLAUDE.md` e as receitas da seção 7 do `PROMPT_MESTRE.md`. Os prompts usam o prefixo fixo da `ART_BIBLE.md` §9._

## Receitas e custo unitário

| Receita | Passos | Créditos |
|---|---|---|
| **H — Herói** | `nano-banana-pro` (9) → image-to-3d `latest`, PBR, remesh, 2k (30) | **39** |
| **M — Médio** | `nano-banana` (3) → image-to-3d `latest`, PBR, remesh, 2k (30) | **33** |
| **P — Pequeno** | `nano-banana` (3) → image-to-3d `meshy-t2` com textura (15) | **18** |
| **G — Godot** | Malha modular no Godot com material PBR (texturas CC0 do ambientCG/Poly Haven) | **0** |
| **Hellem** | conceito `nano-banana-pro` em A-pose (9) → image-to-3d (30) → rigging (5) → animations, 3 por ação | 44 + 3 por animação |

**Regra das tentativas:** cada asset pode ter **uma** nova tentativa (pela regra do `CLAUDE.md`). Por isso existe a reserva de ~15% em cada lote.

## Fase 0 — teste de estilo (feito)

| Asset | Receita | Tris | Tamanho | Créditos | Status |
|---|---|---|---|---|---|
| Console de rádio principal | H (textura 4k) | 35.791 | 1,29 × 1,20 × 0,84 m | 39 | ✅ Aprovado → `assets/models/station/radio_console.glb` |
| Microfone de mesa | P | 3.933 | 0,21 × 0,30 × 0,32 m | 18 | ✅ Aprovado → `assets/models/props/desk_microphone.glb` |
| _(teste do pipeline, setup)_ | `meshy-t2` sem textura | — | — | 5 | Só teste |
| **Total gasto** | | | | **62** (57 na Fase 0) | |

## Fase 1 — protótipo greybox

**0 créditos.** Tudo em caixas, cilindros e materiais básicos no Godot. Exceção: os dois assets aprovados acima entram já no protótipo.

## Fase 3 — vertical slice (Missão 1)

### P1 — essencial (lotes de até 150, cada um com aprovação do Allan)

| # | Asset | Cat. | Receita | Tris alvo | Créditos | Lote |
|---|---|---|---|---|---|---|
| 1 | Banco de monitores (3 CRTs em rack) | Estação | H | 30k | 39 | 1 |
| 2 | Painel de energia (relés, amperímetros, alavancas) | Estação | H | 30k | 39 | 1 |
| 3 | Gerador diesel | Estação | H | 25k | 39 | 1 |
| 4 | Console de controle do robô | Estação | H | 30k | 39 | 2 |
| 5 | Deck de fita de rolo (Arquivo) | Estação | H | 25k | 39 | 2 |
| 6 | Porta blindada | Estação | H | 15k | 39 | 2 |
| 7 | Robô: chassi com esteiras | Robô | H | 15k | 39 | 3 |
| 8 | Robô: cabeça-câmera com farol | Robô | H | 10k | 39 | 3 |
| 9 | Robô: braço com garra | Robô | M | 8k | 33 | 3 |
| 10 | Hellem: modelo, rig e 6 animações (andar, andar olhando para trás, parada, olhar em volta, andar ferida, abrir porta) | Personagem | Hellem | 40k | 62 | 4 |
| 11 | Cabine de pedágio | Cidade | M | 8k | 33 | 4 |
| 12 | Vagão de carga tombado | Cidade | M | 8k | 33 | 4 |
| 13 | Porta do elevador da Linha Norte | Cidade | M | 6k | 33 | 5 |
| 14 | Poste de luz da ponte | Cidade | P | 2k | 18 | 5 |
| 15 | Portão da pista (barreira da Defesa Civil) | Cidade | P | 4k | 18 | 5 |
| 16 | Portão da passarela | Cidade | P | 3k | 18 | 5 |
| 17 | Portão do pátio com corrente | Cidade | P | 4k | 18 | 5 |
| 18 | Válvula V-3 (volante) | Túnel | P | 3k | 18 | 5 |
| 19 | Caixa de junção do VS-N1 | Túnel | P | 2k | 18 | 6 |
| 20 | Luminária de emergência de sódio | Estação | P | 2k | 18 | ✅ feito (12/10) |
| 21 | Lâmpada com gaiola (pendente) + arandela + fluorescente | Estação | P ×3 | 2–5k | 54 | ✅ feito (12/10) |
| 22 | Fone de ouvido do operador | Objeto | P | 3k | 18 | 6 |
| 23 | Rolo de fita magnética | Objeto | P | 2k | 18 | 6 |
| 24 | Lanterna | Objeto | P | 2k | 18 | 6 |
| | **Subtotal P1** | | | | **704** | |
| | Reserva para novas tentativas (~15%) | | | | **~105** | |
| | **Total P1 com reserva** | | | | **~809** | |

### P2 — se sobrar crédito ou no mês seguinte

| Asset | Receita | Créditos |
|---|---|---|
| Terminal do Quadro de Sinais | M | 33 |
| Doca e carregador do robô | M | 33 |
| Cadeira do operador | M | 33 |
| Armário de arquivo | M | 33 |
| Estante de fitas | M | 33 |
| Bancada da oficina | M | 33 |
| Painel de sensores (VS-N1, SG-N2) | M | 33 |
| Carros abandonados (2 variações) | M ×2 | 66 |
| Ventilador de duto, disjuntor geral, barricada da Defesa Civil, lixeira | P ×4 | 72 |
| Objetos pequenos: telefone de campo, caneca, prancheta, caixa de ferramentas, garrafa térmica, rádio portátil, pasta do livro de obras | P ×7 | 126 |
| Hellem: mais 4 animações (escalar, cair, falar no rádio, andar agachada) | animations | 12 |
| **Total P2** | | **507** |

### G — feito no Godot (0 crédito)

| Asset | Como |
|---|---|
| Salas, corredores, teto, pisos e escadas da estação | Kit modular (paredes de 1 m, 2 m e 4 m; cantos; portas) com concreto CC0 e faixa pintada |
| Tubulação, eletrocalhas e conduítes | Cilindros e caixas por código, com material de aço pintado |
| Ponte Norte (pista, passarela, pilares, guarda-corpo) | Modular, com concreto e aço CC0. Vista só por câmera (640×480). |
| Ruas, canal e água, prédios de fundo | Blocos com texturas CC0. A água é um shader com chuva. |
| Túnel de serviço | Modular, com água rasa (shader) e grade |
| Mesa de mapa | Moldura modular mais a tela CRT (SubViewport) |
| Telas de CRT, ponteiros e mostradores que se mexem | Shader e malhas simples por cima dos modelos do Meshy |
| Etiquetas e estênceis legíveis | Decals feitos por nós, com fonte OFL |

## Fase 4 — o saldo de outubro até o fim (12/10, pedido do Allan: "faça tudo até acabar os créditos")

Tudo no modo realista (`ai_model: latest`), com conceito `nano-banana-pro`. As peças que se mexem saíram do Auto Split + `dev/articulate`.

| Asset | Cap. | Uso | Créditos | Status |
|---|---|---|---|---|
| Caixa de junção do cabo K (`station/k_riser`, articulado: o cabo de baixo) | 5 | Poço da K-49: o cabo que o jogador corta | 49 | ✅ |
| Amplificador de antena "AP-49" (`station/antenna_amplifier`) | 5 | Ao lado do rádio; ponteiro e 3 lâmpadas vivos (`fit_overlays`) | 39 | ✅ |
| Teo (`characters/teo`, rig) | 3 | CAM-04: lidera o grupo | 44 | ✅ |
| Sobrevivente (`characters/survivor_1`, rig) | 3 | CAM-04: no grupo | 44 | ✅ |
| Rack do retransmissor K com o gravador em loop (`tunnel/k_rack`, articulado: os rolos) | 2 | Sala K | 49 | ✅ |
| Caixa do fusível K (`tunnel/k_fuse`; o porta-fusível é separado no Godot) | 2 | Sala K | 39 | ✅ |
| Alicate isolado (text-to-3d) | 5 | Poço da K-49 | 30 | ❌ Rejeitado: forma errada e sem textura; sem crédito para outra tentativa |
| **Total** | | | **294** | Saldo depois: 15 (conta 1: 2, conta 2: 13) |

## Fase 5 — acabamento com a chave nova (13/10)

| Asset | Créditos | Onde | Situação |
|---|---|---|---|
| Clipes da Hellem: cortar solda, baixar a antena, apontar (text-to-motion prime + animação no rig dela) | 39 | K-49, CAM-04 | ✅ |
| Escada (biblioteca de animações, no rig dela) | 6 | Poço da K-49 | ✅ |
| Maçarico de corte (`props/cutting_torch`) | 39 | Mão da Hellem, maleta | ✅ |
| Lanterna (`props/flashlight`) | 39 | Mão da Hellem e do operador | ✅ |
| Kit de oxicorte: cilindros, reguladores e carrinho (`props/gas_kit`) | 39 | Ao lado da porta K-49 | ✅ |
| Clipes da Hellem: pegar a caneca no tambor, beber e devolver; tirar a lanterna da alça (tocado ao contrário para guardar) | 39 | Casa dela, tarefas no arquivo | ✅ |
| Clipes não usados: caneca sentada (não devolve no mesmo lugar), guardar a lanterna (outro ponto da alça) | 26 | — | ❌ |
| Escada: "Ladder Climb Finish" e "Slow Ladder Climb" da biblioteca (montar e sair da escada) | 6 | Poço da K-49 | ✅ |
| Montar na escada por texto (saiu descendo de um degrau alto e andando de costas) | 13 | — | ❌ |

O total gasto em 13/10, somando os assets da outra sessão (robô, túnel, sobreviventes), foi de ~800 créditos pelo ledger.

## Orçamento de polígonos e presets do Meshy

_Pedido do Allan (15/10/2026): gerar cada asset com a quantidade de polígonos, a topologia, o modo adaptativo e o Ultra de que ele precisa, e acompanhar toda novidade do Meshy._

**O que cada opção faz**

| Opção | O que muda no jogo |
|---|---|
| **Polígonos** (`target_polycount`) | Quanto mais polígonos, mais redonda e detalhada é a forma, e mais pesado o modelo fica para a placa de vídeo. |
| **Quad ou triângulo** (`topology`) | Não muda nada na tela, porque o Godot desenha tudo em triângulos. Quad deforma melhor quando o modelo é animado (cotovelos, joelhos, ombros) e é mais fácil de editar no Blender. |
| **Adaptativo** (`decimation_mode` 1–4: ultra, alto, médio, baixo) | Põe mais polígonos onde há detalhe (rosto, parafusos, bordas, letras) e menos nas superfícies lisas. Com o mesmo peso, a forma fica melhor. O número exato não é controlado: o `meshy.py` conta os triângulos ao baixar e avisa quando passam do orçamento. |
| **Ultra** (`geometry_resolution` 2k/4k, +5 créditos) | Esculpe a forma numa grade mais fina antes de reduzir os polígonos: saem bordas, sulcos e relevos mais nítidos sem pesar mais no jogo. O 4k não existe no multi-image (lá o preset usa 2k). |
| **Remesh** (`should_remesh`) | É ele que aplica a contagem e a topologia. Sem remesh, o `latest` entrega a malha bruta, com contagem livre. Os presets ligam o remesh sempre. |

**Medição dos modelos atuais (15/10):** 56 modelos somam 1,21 milhão de triângulos, com mediana de 18,7 mil por modelo. Os consoles têm 50 a 61 mil, os personagens cerca de 31 mil e o operador 62 mil. Tudo isso está bem dentro do que o PC de teste (RTX 2050) e o Steam Deck aguentam. As texturas pesam mais do que a geometria.

**Presets** (`python3 tools/meshy/meshy.py create <endpoint> --preset <classe> ...`; um `-p` explícito sempre vence o preset):

| Preset | Para quê | Topologia | Polígonos | Ultra | Teto avisado |
|---|---|---|---|---|---|
| `character` | Hellem, operador, sobreviventes (rig + animação, vistos de perto) | quad | 50 mil fixo | 4k (2k no multi-image) | 60 mil |
| `hero` | O que a câmera ou a mão encontra de perto: consoles, volante, braço, ferramentas na mão, peças que se mexem | triângulo | adaptativo alto | 4k (2k no multi-image) | 120 mil |
| `prop` | Objetos comuns vistos a partir de 1 m: caixas, canecas, cadeiras, caixotes | triângulo | 25 mil fixo | 2k | 35 mil |
| `background` | Fundo, cidade distante, cenários que só aparecem na CCTV (640×480) | triângulo | 8 mil fixo | não | 12 mil |

- **Custo:** com o Ultra, um image-to-3d com textura custa 35 créditos em vez de 30. O `background` continua em 30.
- **Modelo antigo fora do orçamento:** um remesh de 5 créditos com `--preset` refaz a contagem e a topologia. Isso só funciona enquanto a tarefa de origem existe, ou seja, por 3 dias; depois, passe o `.glb` como `model_url`.
- **Regras que continuam valendo:** `ai_model: latest`, nunca `meshy-t2` em objeto visível, e peças móveis planejadas para o Auto Split.
- **Da skill do Meshy (`meshy-3d-generation`):**
  - o preset `character` gera em pose A (`pose_mode: a-pose`), que encaixa melhor no rig;
  - todos os presets com textura pedem PBR (`enable_pbr`);
  - um LOD sai de um remesh da tarefa que já existe, nunca de outra geração;
  - o rigging já entrega os clipes de andar e correr, então use esses antes de pagar por animação;
  - o UV unwrap aceita no máximo 40 mil faces.
  - A skill usa o `meshy-cli`, mas aqui continuamos com o `meshy.py`, por causa do ledger e da reserva de créditos.

**Novidades do Meshy:** rode `python3 tools/meshy/meshy.py news` antes de cada lote. Ele compara a documentação online com `tools/meshy/meshy-docs.txt`, e `--update` atualiza a cópia. As novidades que interessam ao projeto (até 14/10/2026):
- **Auto Split dirigido** (`by_parts`, setembro): basta descrever as partes ("rodas", "tampa", "alça") para separá-las. Serve para as peças móveis, e também para **remover** um pedaço gerado a mais: separa e apaga a parte no `dev/articulate`. Desde 16/09 aceita uma tarefa texturizada como entrada. O corte devolve as peças sem textura, e o `dev/articulate` reprojeta a textura nelas.
- **Inpaint de imagem** (só no site, julho): repinta uma área da imagem de referência antes de gerar o 3D. Também serve para tirar um objeto da imagem antes de ele virar malha.
- **Meshy 7.1 e Ultra 4k** (18/09): o `latest` já aponta para o 7.1.
- **Animações em lote** (02/09): até 10 ações num arquivo só, 3 créditos cada (`action_ids`).
- **`model_url` até 400 MB** (14/10) no remesh, rigging, retexture etc.
- **Ainda não está na API em 15/10:** remover ou editar partes de um modelo 3D com IA direto pelo prompt. O 3D Agent do site diz que "não suporta edição 3D direta". Se aparecer no `news`, avaliar antes de gerar do jeito antigo.

## Orçamento de créditos

| Mês (ciclo do dia 11) | Disponível | Uso planejado |
|---|---|---|
| 11/10 → 11/11/2026 | 1095 → **1038 agora** | Fase 0: 57. **Fase 1: 0.** O resto **expira em 11/11** (a API mostra que os créditos mensais não acumulam). |
| 11/11 → 11/12/2026 | 1100 | Fase 3: P1 (~809 com reserva) + parte do P2 (~290) |
| 11/12 em diante | 1100/mês | P2 restante + capítulos 2–5, planejados mês a mês na Fase 4 |

> **Decisão para o Allan (Portão A):** ~1000 créditos deste ciclo vão expirar em 11/11. A Fase 1 não gasta nada, e o `PROMPT_MESTRE` manda não gastar com arte antes do Portão B. Existe uma exceção razoável: os equipamentos da estação (itens 1–6) existem em qualquer versão do design, então gerá-los antes de 11/11 aproveita créditos que seriam perdidos. Veja o relatório do Portão A.

## Disco e LFS

| Tipo | Tamanho medido |
|---|---|
| Herói 4k (console): GLB + texturas que o Godot extrai | ~65 MB (33 MB + 32 MB) |
| Pequeno 2k (microfone) | ~15 MB (7,5 + 7,3) |
| Herói 2k (estimativa) | ~25 MB |

- **Estimativa do P1 + P2:** ~45 assets → **~1 GB** em `assets/`, mais ~1 GB das fontes em `assets_src/`.
- **Limites:** cabe no disco (20 GB livres) e na cota de LFS do GitHub (10 GiB de armazenamento e 10 GiB/mês de banda no plano gratuito).
- **Regra:** apagar de `assets_src/` os resultados rejeitados (o ledger fica).

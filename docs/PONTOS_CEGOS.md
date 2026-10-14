# PONTOS CEGOS — prompt mestre para a IA fazer jogo 3D com som realista

_Pedido do Allan (14/10/2026): "prompt mestre dos pontos cegos da IA para desenvolver jogos 3D e som realista". Leia antes de mexer em qualquer coisa que se veja ou se ouça. Complementa o `PROMPT_MESTRE.md` (missão e fases) e o `docs/ACABAMENTO.md` (padrão de animação e contato)._

## 0. A regra que resolve quase tudo

A IA escreve código e números, mas:
- **não vê** a tela em movimento (só fotos que ela mesma pede);
- **não ouve** nada;
- **não sente** o controle na mão;
- **não conhece** a máquina de quem vai jogar.

Por isso, **todo "ficou bom" precisa virar uma medida ou uma imagem olhada**. Se não deu para medir, o relatório diz "não verificado", e o Allan decide se testa.

| Sentido que falta | Como compensar neste projeto |
|---|---|
| Visão em movimento | Quadros seguidos (`dev/noise_audit`, Movie Maker), nunca uma captura só |
| Visão de detalhe | Recorte ampliado do ponto de contato, olhado com Read |
| Audição | `tools/audio/report.py` (volume, pico, cliques, graves, tempo de reverberação e espectrograma em PNG) sobre os arquivos e sobre a mixagem real gravada pelo `dev/audio_capture.tscn` (seção 2.14) |
| Tato e conforto | Registro de playtest (`PlaytestLog`) e perguntas objetivas ao Allan |
| Hardware alheio | Medir no PC do amigo (RTX 2050); nunca extrapolar do Mac M4 sem dizer |

## 1. Pontos cegos do 3D

Cada item: **o erro típico da IA → como aparece → como medir aqui.**

### 1.1 Escala e eixos
- **Erro:** confiar no tamanho que o modelo "deveria" ter; trocar +Z por −Z; virar o modelo de costas.
- **Aparece:** porta de 1,4 m, caneca do tamanho de um balde, personagem andando de ré.
- **Medir:** 1 unidade = 1 metro. `dev/capture.tscn --model=... --front` (grade de 10 cm). No Godot a frente é **−Z**; o glTF chega com +Y para cima. Referências: porta 2,0–2,1 m, olhos a 1,6–1,7 m, degrau 17–18 cm, bancada 0,75–0,9 m.

### 1.2 Normais, faces e "massinha"
- **Erro:** aceitar o sombreamento do modelo gerado; esquecer que os GLB sem textura do Meshy vêm **sem normais**.
- **Aparece:** superfície amassada, face preta, parede que some de um lado.
- **Medir:** `dev/mesh_quality.gd` (índice de amassado em graus), `"smooth"` em `data/asset_fixes.json`, captura com luz rasante.

### 1.3 Coisas no mesmo lugar
- **Erro:** duas faces no mesmo plano (z-fighting), objeto flutuando 2 cm, objeto atravessando parede.
- **Medir:** `dev/qa_world.tscn` em todos os cenários e capítulos afetados (roda também nos testes).

### 1.4 A IA vê foto, o jogador vê vídeo
- **Erro:** aprovar um quadro parado.
- **Aparece:** cintilação, serrilhado que "anda", rastro do TAA, pé escorregando, efeito antes da causa.
- **Medir:** `dev/noise_audit.tscn` (parado e com `--pan`), Movie Maker quadro a quadro e o padrão do `ACABAMENTO.md`.

### 1.5 Luz e exposição
- **Erro:** ajustar a luz numa captura e esquecer a lanterna, o apagão e a visão noturna; luz sem fonte visível.
- **Aparece:** estouro branco perto da câmera, preto puro sem forma, sombra serrilhada.
- **Medir:** capturas nos estados de luz do capítulo; `dev/probe_shadow_light.tscn` para achar a luz culpada. O piso de cinza (`post_station`) existe porque preto puro esconde tudo.

### 1.6 Memória de vídeo e desempenho
- **Erro:** estimar. Caso real (13/10): 483 texturas sem compressão de GPU = **6,9 GB** de VRAM, numa placa de 4 GB.
- **Medir:** `--perf=1`, `tools/compress_textures.py`, o teste `test_texture_imports`. O Mac M4 não representa a RTX 2050 nem o Steam Deck: diga em qual máquina mediu.

### 1.7 Plataforma
- **Erro:** achar que o que roda no editor do Mac roda no `.exe`.
- **Pontos conhecidos:**
  - o import headless não roda o `detect_3d` (texturas ficam sem compressão);
  - o `.pck` exportado diferencia maiúsculas de minúsculas, e o disco do Mac não: `res://Foo.png` ≠ `res://foo.png` só depois de exportar;
  - Metal (Mac), Vulkan e D3D12 (Windows) dão diferenças pequenas de sombra e de precisão;
  - tela cheia, escala de interface e 1280×800 do Deck.
- **Medir:** exportar e rodar o pacote; conferir caminhos com o nome exato do arquivo.

### 1.8 Conforto e controle
- **Erro:** decidir sensibilidade, balanço de cabeça, campo de visão e velocidade sem jogar.
- **Aparece:** enjoo, "andar na lama", mira que escapa.
- **Medir:** não dá. Opções nas configurações (reduzir efeitos, inverter Y, FOV) e pergunta direta ao Allan depois de um playtest.

### 1.9 Assets gerados por IA
- **Erro:** aceitar sombra "pintada" na textura, peça que deveria se mexer colada no resto, estilo diferente do resto da cena.
- **Medir:** inspeção de 4 ângulos, comparação com o `ART_BIBLE.md`; peças móveis separadas com Auto Split antes de animar.

### 1.10 Estado e tempo
- **Erro:** testar só o caminho feliz.
- **Aparece:** objeto que reaparece depois de carregar o save, relógio que corre na pausa, ação cortada no Alt+Tab.
- **Medir:** testes de save/replay e o jogador aleatório (`test_fuzz_nights`).

## 2. Pontos cegos do som (a IA não ouve)

### 2.1 Volume e pico
- **Erro:** escolher `volume_db` "de cabeça" em cada chamada; nada garante que a soma não estoura.
- **Aparece:** um clique de botão mais alto que o gerador; distorção quando vários sons tocam juntos.
- **Medir:** `tools/audio/report.py` dá o volume percebido (LUFS, norma ITU-R BS.1770) e o pico de cada som. Regras:
  - nenhum arquivo passa de **−1 dBFS** de pico (o teste `test_audio_assets` confere);
  - a mixagem gravada do jogo (`dev/audio_capture.tscn`) fica perto de **−24 LUFS** integrado, a referência da ASWG-R001 para jogos de PC e console, com pico abaixo de −1 dBTP;
  - o bus Master tem um limitador (teto de −1 dB) para o pior caso.
- **Achado (14/10):** o Eco antigo chegava a **+2,6 dBTP** (distorce no conversor). Na sala de rádio, a mixagem medida dá −22,7 LUFS.

### 2.2 Cliques
- **Erro:** loop cuja ponta não encaixa no começo; som que começa ou para de repente; nível de corrente contínua (DC) no sinal.
- **Aparece:** "tic" a cada volta do loop; estalo no `stop()`.
- **Medir:** o relatório mede o salto na emenda do loop e o DC. Regra: emenda menor que o maior passo normal do próprio som, DC abaixo de 0,5 %, fade de pelo menos 2 ms no começo e no fim de todo som curto.
- **Achado (14/10):** relé, disjuntor, passos e "thunk" antigos tinham DC de 0,8 a 2,4 %.
- **Como o `foundry.py` evita:** ruído moldado no domínio da frequência (dá a volta em si mesmo) e tons com um número inteiro de ciclos no loop; o ponto do loop vai num bloco `smpl` do WAV, que o Godot lê ao importar.
- **Achado (14/10), o loop que nunca para:** o elevador do robô tocava o loop do zumbido como se fosse um som curto, um novo a cada 0,45 s, e **nenhum parava**: depois de cada viagem, ~13 loops ficavam tocando para sempre. Agora um som curto nunca vive mais que uma passada do próprio som (`AudioDirector._free_when_done`), e o elevador tem um motor que liga e desliga com ele.

### 2.3 Taxa de amostragem e serrilhado
- **Erro:** sintetizar a 22 kHz (corta tudo acima de 11 kHz: som abafado, "de brinquedo"); onda dente de serra ingênua (gera frequências fantasmas).
- **Medir:** espectrograma. Regra: 44,1 kHz; osciladores com banda limitada (soma de harmônicos abaixo de Nyquist, ou PolyBLEP).
- **Achado (14/10):** toda a síntese antiga era de 22 kHz. Os arquivos novos são de 44,1 kHz e o import é PCM (`[importer_defaults]` no `project.godot`), sem a compressão com perda que o Godot usa por padrão.

### 2.4 Repetição ("metralhadora")
- **Erro:** o mesmo arquivo a cada passo, a cada clique.
- **Aparece:** o cérebro percebe a cópia em 3 repetições.
- **Regra:** várias variações gravadas (4 a 8 para passos), nunca a mesma duas vezes seguidas, variação de altura de ±3 a 6 % e de volume de ±1,5 dB. Loops de ambiente com 15 s ou mais, ou camadas com períodos diferentes, para não "girar" à vista.

### 2.5 Espaço e direção
- **Erro:** som 2D para algo que tem lugar no mundo; `unit_size` chutado.
- **Regra:** tudo que tem fonte no mundo é `AudioStreamPlayer3D` preso à fonte. Só o que é do próprio corpo (passos, respiração, lanterna na mão) e a interface ficam 2D. A queda com a distância é de −6 dB a cada vez que a distância dobra (fonte pontual).

### 2.6 Acústica da sala (o maior buraco do "som de estúdio")
- **Erro:** nenhum reverb. Concreto sem eco soa como um som colado no ouvido.
- **Física:** tempo de reverberação de Sabine, `RT60 = 0,161 · V / A`, com V o volume da sala (m³) e A a soma de área × coeficiente de absorção. Sala de concreto vazia: vários segundos; com móveis, papel e gente: cerca de 1 s.
- **Neste projeto:**
  - `data/acoustics.json` guarda os materiais de cada sala; as medidas vêm das constantes da `Station`;
  - `tools/audio/reverb_fit.py` calcula o RT60 de Sabine e acha os parâmetros do reverb do Godot que dão esse tempo (com um modelo do próprio código do reverb);
  - o `RoomAcoustics` aplica o reverb da sala onde o jogador está nos buses SFX e Radio, deslizando em meio segundo ao passar por uma porta.
- **Verificado no motor (14/10):** pulso gravado em cada sala, tempo medido na faixa de 500 Hz–1 kHz:

  | Sala | Sabine | Medido no Godot |
  |---|---|---|
  | Rádio | 1,64 s | 1,73 s |
  | Arquivo (papel abafa) | 0,76 s | 0,79 s |
  | Energia | 1,75 s | 1,83 s |
  | Oficina | 1,98 s | 2,08 s |
  | Corredor | 3,03 s | 3,20 s |

- **A medir de ouvido (Allan):** o quanto de reverb fica na mistura é um número só, `mix_offset_db` (hoje −12 dB: a cauda fica 1 a 4 dB abaixo do som direto a 1,5 m; a física de concreto nu daria uns 10 dB a mais).
- **Pegadinhas do Godot 4.6 (lidas no código-fonte):**
  - no `AudioEffectReverb`, `damping` maior deixa o reverb **mais brilhante**, não mais abafado (o filtro interno sobe de 2,5 kHz para 10 kHz);
  - um `Area3D` com `reverb_bus_enabled` manda o som **só** para o bus de reverb: o bus original (e o volume dele nas configurações) deixa de valer para esse som. Por isso o reverb aqui fica nos próprios buses, e não em áreas;
  - o tempo de reverberação depende da frequência: um pulso grave mede até 50 % mais longo que a faixa de 500 Hz–1 kHz. Meça sempre na mesma faixa;
  - no `AudioEffectCompressor`, o quanto o sinal passa do limiar é multiplicado por 2,08 antes do `ratio` (`audio_effect_compressor.cpp`): a redução é cerca do dobro da conta de livro.

### 2.7 Oclusão
- **Erro:** o som atravessa paredes como se não existissem.
- **Aparece:** o gerador soa igual no corredor e dentro da sala de energia.
- **Regra:** com uma parede no caminho, o som perde os agudos (passa-baixas por volta de 500–900 Hz) e uns 6–12 dB. Ele chega pela porta, não pela parede.
- **Neste projeto:** o `RoomAcoustics` traça uma linha do ouvinte até cada som 3D (no lançamento dos curtos e a cada 0,1 s nos loops). Se uma parede ou um móvel fixo estiver no caminho, o som passa para o bus "Muffled" do próprio bus (passa-baixas de 700 Hz, −6 dB). A carcaça onde o som está (o console, a caixa do gerador) não conta como parede; pessoas e o robô também não.

### 2.8 Coerência física
- **Erro:** detalhe técnico errado que um ouvido treinado pega.
- **Exemplos deste projeto:**
  - a rede brasileira é de **60 Hz** (zumbido de transformador em 120 Hz, porque a magnetostrição vibra duas vezes por ciclo); o código tinha 50 Hz num lugar e 60 Hz no outro;
  - gerador a diesel de 60 Hz com 4 polos gira a 1800 rpm; com 6 cilindros, a explosão bate a 90 Hz (medido no loop novo: autocorrelação de 0,90 em 1/90 s);
  - o regulador segura a rotação: **carga não sobe o tom**, deixa o motor mais "pesado", com uma queda de 2 a 4 % e uma engasgada quando entra carga grande. O som antigo subia o tom em 20 % com a carga, e continuava tocando com o gerador desligado (`GeneratorSound`);
  - objeto maior soa mais grave; metal soa longo, madeira e papel soam curtos;
  - a velocidade do som é 343 m/s: o eco de uma parede a 10 m chega 58 ms depois.

### 2.9 Sincronia
- **Erro:** passo por cronômetro em vez de pelo pé tocando o chão; som tocado antes do contato.
- **Regra:** o som sai no quadro do contato (`ACABAMENTO.md`). Passos vêm do pé plantado na animação.
- **Neste projeto:** `FootPlants` lê a altura dos ossos dos pés do operador e da Hellem; o passo toca quando o pé desce e para perto do chão, no piso que está debaixo dele (`RoomAcoustics.surface_at`: concreto, concreto úmido do corredor, poça ou a chapa de aço do elevador; os degraus de ferro da escada da K-49 para a Hellem).

### 2.10 Mascaramento
- **Erro:** drone, gerador e ventilação brigando na mesma faixa grave; a voz do rádio enterrada.
- **Medir:** espectrograma da mixagem. A voz do rádio mora em 300 Hz–3,4 kHz (faixa de telefone); o resto abre espaço quando ela fala (ducking).
- **Neste projeto:** o bus Ambience tem um compressor com sidechain na voz: o ambiente abaixa 3,6 dB enquanto ela fala.
- **Cuidado ao medir:** a primeira medida deu 6 dB, mas era o drone subindo e descendo sozinho entre as duas janelas. Contra um tom fixo, eram 0,6 dB. Meça contra um sinal parado, ou nas mesmas janelas com e sem a causa.

### 2.11 O alto-falante do jogador
- **Erro:** desenhar o susto em 28–40 Hz.
- **Aparece:** em notebook, no Deck e em fone barato, quase nada abaixo de ~120 Hz sai.
- **Medir:** a coluna `low` do relatório (parte da energia abaixo de 120 Hz). Medido nos sons antigos (14/10): passos 90 %, disjuntor 95 %, thunk 97 %, Eco 82 %. Num notebook, os passos e as pancadas quase não existiam. Nos novos: passos 4 a 11 %, thunk 55 %, disjuntor 53 a 76 %, Eco 66 % (a varredura grave leva harmônicos).
- **Regra:** todo grave importante carrega harmônicos audíveis (o cérebro reconstrói a fundamental que falta). Conferir a soma em mono.

### 2.12 Silêncio com intenção
- **Erro:** encher tudo de som.
- **Regra:** o `PROMPT_MESTRE.md` pede silêncio usado com intenção. O corte para o nada no Eco só funciona se o resto da noite tiver camadas.

### 2.13 Licenças e acessibilidade
- Todo som gravado de fora é CC0 ou royalty-free, registrado em `docs/CREDITS.md`. Os gerados pelo `foundry.py` são originais do projeto.
- Nenhuma informação importante pode existir só no som: legenda, luz ou ponteiro também mostram.

### 2.14 Como "ouvir" sem ouvido (comandos)

```bash
# Gerar os sons (procedurais, com sementes fixas) e medir
uv run --with numpy --with scipy python3 tools/audio/foundry.py [nome ...]
uv run --with numpy --with scipy --with pillow python3 tools/audio/report.py assets/audio/sfx --png=dev/out/audio/png
# Reverb das salas a partir de data/acoustics.json
uv run --with numpy --with scipy python3 tools/audio/reverb_fit.py
# Gravar a mixagem real do jogo (headless, em tempo real) e medir
$GODOT --headless --path . res://dev/audio_capture.tscn -- --scene=res://scenes/station/station.tscn --secs=8 --out=dev/out/audio/x.wav --view=x,y,z,yaw,pitch
$GODOT --headless --path . res://dev/audio_capture.tscn -- --scene=res://scenes/station/station.tscn --impulse --wait=3 --secs=5 --out=dev/out/audio/rt60_x.wav --view=...
uv run --with numpy --with scipy --with pillow python3 tools/audio/report.py dev/out/audio/rt60_x.wav --rt60
```

Olhe o PNG do espectrograma com Read, como se olha uma captura.

## 3. O que só o Allan pode julgar

Medida não substitui ouvido nem mão. Depois de mexer em som ou em sensação, peça ao Allan, em lista curta:
1. ouvir a mesma cena **de fone e no alto-falante do Mac**;
2. dizer se algum som "cansa" (repetição) ou "pula" (alto demais);
3. dizer se as salas soam diferentes umas das outras;
4. dizer se algo enjoa ou incomoda no movimento.

## 4. Antes de cada commit

- [ ] Medi o que mudei (número ou imagem olhada), não estimei.
- [ ] 3D: escala, normais, `qa_world`, quadros em movimento, luz nos estados do capítulo.
- [ ] Som: `report.py` sem pico acima de −1 dBFS, sem clique de loop, sem DC; variações para o que repete; som no quadro do contato; `low` abaixo de ~0,8 no que precisa ser ouvido em alto-falante pequeno; um som curto nunca é um loop.
- [ ] Testes headless passando.
- [ ] O relatório separa "verificado" de "não verificado".

## 5. Prompt para colar em qualquer projeto

Use o bloco abaixo como abertura de uma sessão de IA em outro jogo 3D:

```text
Você vai desenvolver um jogo 3D. Você não vê a tela em movimento, não ouve o som, não sente o
controle e não conhece a máquina do jogador. Trate cada um desses pontos como um ponto cego e
compense com medida:

1. Nunca diga que algo "ficou bom" sem uma medida ou uma imagem que você mesmo olhou. O que não
   der para medir, marque como "não verificado".
2. 3D: confira escala em metros (1 unidade = 1 m) e a direção da frente; normais e faces
   invertidas; faces no mesmo plano (z-fighting); objetos flutuando ou atravessando; cintilação e
   serrilhado em quadros seguidos (nunca um quadro só); exposição em todos os estados de luz;
   memória de vídeo e desempenho medidos na máquina-alvo; o build exportado (caminhos com
   maiúsculas, compressão de textura).
3. Animação: o efeito só depois da causa; contato real (sem folga e sem atravessar); pés sem
   escorregar; peso (aceleração no começo e no fim).
4. Som:
   - sintetize ou importe a 44,1 kHz; nenhum pico acima de -1 dBFS; mixagem perto de -24 LUFS;
   - nenhum clique: loops com emenda contínua, fades curtos, sem DC;
   - variações e sem repetir o mesmo arquivo em seguida (pitch +-3-6 %, volume +-1,5 dB);
   - um som em loop nunca é tocado como som curto (ele não termina nunca);
   - tudo que tem fonte no mundo é 3D e preso à fonte;
   - reverb pela sala (RT60 de Sabine a partir do volume e dos materiais), conferido no motor
     com um pulso gravado e medido na faixa de 500 Hz a 1 kHz;
   - oclusão: parede no caminho tira agudos e volume;
   - física coerente (rede de 50 ou 60 Hz conforme o país, tamanho -> altura, material -> duração);
   - som no quadro do contato (passos pelo pé plantado);
   - graves importantes com harmônicos audíveis em alto-falante pequeno;
   - silêncio usado de propósito.
5. Para "ouvir" sem ouvido: exporte cada som e a mixagem gravada do jogo para WAV e meça volume
   (LUFS), pico, emenda de loop, DC e espectrograma (gere a imagem e olhe).
6. Leia o código-fonte da engine quando um parâmetro tiver nome ambíguo; não confie no nome.
7. No fim, peça ao humano só o que não dá para medir: ouvir de fone e no alto-falante, conforto
   do movimento, se algo cansa ou assusta.
```

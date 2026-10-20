# PLAYTEST 03 — a noite 2 jogada inteira "como pessoa"

_14/10/2026, à noite. O Claude jogou a **noite 2 (m02, "Energia Fantasma")** do começo ao fim, pelo `dev/human_play.gd`: teclado e mouse simulados pelo mesmo caminho do jogador, decidindo só pelo que estava na tela, depois das correções de 14/10 (K2 pelo salto da pena 3, objetivos com passos, aviso do disjuntor travado, ANALISAR sempre responde)._

**Como comecei a noite 2:** numa cópia do projeto (clonagem APFS) com pasta de dados própria (`DEAD AIR humanplay3`), com um `campaign.json` dizendo que a noite 1 já tinha terminado (desfecho "travessia", confiança 60). O menu ofereceu **CONTINUAR · Noite 2 — Energia Fantasma**, e entrei por ali, como um jogador que voltou no dia seguinte. Não usei `--mission=m02`.

**Desfecho:** LINHA K ISOLADA, 9 de 9 sinais, 3 de 3 transmissões do Teo, a fita da linha K ouvida.

As capturas estão em `dev/out/playtest03/` (pasta ignorada pelo git, só na máquina do Allan). As da primeira meia hora (até o pedido à Hellem) se perderam: outra sessão limpou a pasta da cópia enquanto eu jogava. Elas estão descritas abaixo sem caminho.

## Linha do tempo

| Relógio do jogo | O que fiz | O que vi |
|---|---|---|
| 01:28 | Menu → Continuar → nome → cartela "CAPÍTULO 2 · ENERGIA FANTASMA" | Abertura: a Hellem "quase cochilando na cadeira perto da mesa do mapa". Objetivo: "Explore a estação e fique de olho no gerador". |
| 01:29 | Fui à sala de Energia e entrei no painel | A tela de distribuição é clara: GERADOR 11 U · QUADRO 11 U · CAP. 12 U. |
| 01:30 | Esperei no painel | O gerador passou a 12 U com o quadro em 11 U; o **K1 veio sozinho**. A Hellem: "O ponteiro do gerador mexeu. Ninguém ligou nada." O objetivo virou a lista "Para onde vai a energia a mais?", com três passos. |
| 01:30 | Arquivo → mesa → prancheta ("Ler") | Planta elétrica de 1971 (K0); o passo ficou marcado `[x]`. |
| 01:31 | Sala de Rádio → registrador | O papel diz "PENA 3: ???" e "OBSERVANDO A PENA 3 · PRÓXIMO SALTO EM 9 s". **Em ~12 s veio o salto e o K2.** Aviso: "CONFLITO no quadro: Alimentadores da estação". |
| 01:31 | Quadro → ANALISAR | "NOVO SINAL: K3 — DEDUÇÃO: um alimentador fora da planta"; a folha explica a análise. Objetivo: "Teste a dois, com a Hellem". |
| 01:32 | Rádio → Interfone → "Segurar o alimentador B desligado" | "Tô indo." |
| 01:32 | Banco de câmeras | CAM-01 e CAM-02 apagadas, **a CAM-03 no ar**; a Hellem: "Alimentador B desligado... O que você tá vendo?". K8 na hora (`step_27` perdido). Objetivo: "Siga a linha K", com três passos. |
| 01:34 | Rádio de novo | O status diz "Hellem: perto da mesa do mapa, esperando", com ela na sala de Energia segurando o B (`step_31.png`). Pedi "Religar o B". |
| 01:35 | Corredor, lanterna, olhar para o teto | A etiqueta de latão do cabo (K4) (`step_35.png`, `step_36.png`). |
| 01:35 | Arquivo → fresta da última estante | "Olhar atrás da estante" → K5, e a estante desliza (`step_38.png`, `step_39.png`). |
| 01:36–01:40 | Oficina → robô → túnel | **Aqui eu me perdi** (veja o problema 1). Achei o duto da Sala K às 01:39 (`z67.png`) e o rack às 01:40: K6 (`step_74.png`). Objetivo: "Você achou a Sala K. Decida até as 04:12...". |
| 01:41 | Deck do Arquivo | "SEM ENERGIA — ligue 'Deck de fita (arquivo)' na sala de ENERGIA." Instrução clara (`step_78.png`). |
| 01:42 | Energia: desliguei a CAM-01 e liguei o deck | A chave **S-49 · K** já estava no painel (`step_79.png`, `step_80.png`). |
| 01:42–01:45 | Deck: "Linha K – monitoração (fita em loop)" | A fita com a voz datada D5 04:12, K7 (`step_83.png`). A linha de rótulo da fita ficava escondida atrás do EJETAR (problema 4). |
| 01:46 | Energia: abri a S-49 | A Hellem: "S-49 aberta. Nosso medidor caiu..." (`step_84.png`). **O objetivo continuou "Decida até as 04:12"** (problema 2). |
| 01:46–02:00 | Rádio, segurando [T] | Às 02:00, o objetivo "Tem alguém transmitindo perto de 151 MHz". Sintonizei 151,10 (12 cliques em ">>") e ouvi o Teo (`step_91.png`). |
| 02:40 / 03:20 | [T] no rádio | Teo 2 e Teo 3 (`step_94.png`, `step_96.png`). Entre as transmissões, de novo "Decida..." (`step_92.png`). |
| 03:44 | Rádio | Apareceu o botão "ESPERAR O ECO (nada mais a decidir)", com o objetivo ainda dizendo "Decida" ao lado (`step_97.png`). |
| 04:12 | Eco | Objetivo "O Eco começou. A noite acaba em instantes." Na tela, nada mais muda (`step_99.png`, `shot_e99a.png`). Não avaliei o som. |
| 04:14 | Fim | Cartela "LINHA K ISOLADA", com relatório, 9/9 sinais e 3/3 do Teo (`step_101.png`, `step_102.png`). |

**Tempo:** a investigação inteira (K0 a K8) levou **~18 min do relógio do jogo (01:28 → 01:46)**. Sem contar o túnel, foram poucos minutos reais. A cadeia corrigida em 14/10 **funciona**: nenhum passo ficou travado sem aviso.

## Problemas, por ordem de peso

### 1. Achar o duto da Sala K com o robô é difícil demais (em parte corrigido, 15/10)
- **O que aconteceu:**
  - O túnel é escuro e a imagem do robô é um círculo de farol.
  - O giro do robô tem inércia: um toque curto em A/D girou de 35° a 120°, e às vezes continuou girando depois de soltar.
  - O número "N m" no topo é a **distância até a base**, mas nada diz isso. Achei que fosse um odômetro e voltei andando para trás sem perceber (`step_51`: de 18 m para 5 m).
  - Passei pela boca do duto duas vezes sem vê-la.
  - Gastei ~25 lotes de comandos, e só achei o duto **lendo a posição do robô num save rápido**, o que um jogador não pode fazer.
- **Quando apontei para o oeste**, o duto com a grade chutada é bem visível (`z67.png`).
- **Por que pesa:** o objetivo só diz "O túnel, com o robô". O design (CHAPTER_02 §4.1) diz "duto na parede oeste, a 12 m da escotilha", mas essa informação não chega ao jogador.
- **Sugestões (decisão do Allan):**
  1. a Hellem (ou a etiqueta K4) dizer "o cabo desce para o túnel, parede oeste, uns 12 metros";
  2. o próprio cabo K correndo na parede do túnel até o duto, para o jogador seguir com a luz;
  3. uma bússola ou rumo no HUD do robô ("N 12 m"), e "da base" junto do número.
- **Corrigido em 15/10 (sem mexer no túnel):**
  - o número do HUD do robô agora diz o que é: "BASE 12 m" (`robot.from_base`, PT e EN). No duto ele marca 12 m, a mesma conta que a Hellem e o objetivo usam (captura `rob_kb.png`);
  - assim que a porta soldada é achada (K5), a Hellem diz pelo interfone: "Se esse cabo desce pro túnel de serviço, ele sai pelo duto velho da parede oeste... uns doze metros da base do robô. Manda o robô e olha pra esquerda." (`m02.mara.k_duct`, evento `k_duct_hint` em `data/missions/m02/events.json`, uma vez só e nunca depois do K6). A fala entrou no roteiro de dublagem (nº 112);
  - o passo do objetivo diz o mesmo: "O túnel, com o robô: duto à esquerda, uns 12 m da base" (cabe numa linha);
  - conferido: saindo da base, o duto (com a grade chutada no chão) fica mesmo à esquerda.
- **Falta (sessão do robô):** o próprio cabo K correndo na parede do túnel até o duto.

### 2. Depois de decidir, o objetivo continuava "Decida até as 04:12" (corrigido)
- Abri a S-49 às 01:46, e até as 03:44 o canto continuou mandando decidir (`step_92.png`, `step_97.png`). No fim aparece "ESPERAR O ECO (nada mais a decidir)" ao lado do "Decida".
- Um jogador fica achando que a escolha não valeu e sai mexendo em tudo.
- **Correção:** dois objetivos novos em `data/hints/m02.json`, antes do "decida":
  - `obj.m02.done_isolated`: "A linha K está isolada: a S-49 está aberta. Não falta decidir nada. Espere o Eco às 04:12 (num console, segure [T] para o tempo passar) e fique de ouvido no rádio."
  - `obj.m02.done_cut`: o mesmo, para o fusível cortado.

### 3. O status da Hellem no rádio mentia enquanto ela segurava o B (corrigido)
- Com ela na sala de Energia segurando o B, o rádio dizia "Hellem: perto da mesa do mapa, esperando" (`step_31.png`). É justamente o momento do experimento, quando o jogador precisa saber se ela ainda está lá.
- **Correção:** "Hellem: na sala de Energia, segurando o alimentador B desligado" (`radio.mara_holding_b`), enquanto o B está aberto sem religador contando (a mesma regra que o `MaraActor` usa para mantê-la no painel).

### 4. No deck, o rótulo da fita da linha K ficava embaixo do EJETAR (corrigido)
- A linha "LINHA K · gravação em loop · carimbo D5 04:12 · **voz: não identificada (masculina)**" passava por baixo do botão EJETAR e saía da tela. Justo o "voz não identificada" se perdia (`z83.png`); ele só aparece inteiro no relatório do fim.
- **Correção:** a linha agora quebra em até 3 linhas à esquerda do botão. Linhas curtas continuam na linha de baixo.

### 5. As teclas do robô não aparecem em lugar nenhum da tela (corrigido)
- No console do robô, o rodapé dizia só "[Q] sair" (`step_41.png`). L (lâmpada), R (voltar) e E (braço) estão só no Manual.
- **Correção:** o rodapé do robô diz "W A S D dirigir · [L] lâmpada · [E] braço · [R] voltar · [Q] sair" (`Console.controls_hint()`, chave `ui.robot_controls`). Os outros consoles continuam só com "[Q] sair".
- **Corrigido em 15/10:** com o controle, o rodapé diz "Analógico esquerdo dirigir · (RB) lâmpada · (A) braço · (LB) voltar · (B) sair" (`{move}` em `InputHints.format`), e se reescreve na hora em que o jogador troca de teclado para controle no console (captura `rob_pad.png`).

### 6. Menores (não corrigidos)
- **A fresta da estante** continua oferecendo "[E] Olhar atrás da estante" depois do K5, e apertar de novo não dá resposta nenhuma (`shot_again40.png`). **Corrigido em 15/10:** quando a estante desliza, a fresta deixa de oferecer (teste `test_tag_and_shelf_reveal_the_welded_door`).
- **"Tô indo."** quando peço para religar o B e ela já está no painel.
- **O objetivo do canto se desenha por cima** do título do Quadro e dos cartões K0/K1, e por cima do topo da tela de energia quando tem 3 a 4 linhas (`step_84.png`). É o item 18 do PLAYTEST 02. **Corrigido em 15/10:** num console, o objetivo vira uma linha só no canto de cima à direita, menor, com o título, quantos passos já foram e o próximo ("Siga a linha K (2/3): O túnel, com o robô..."). Andando, ele volta inteiro ao canto esquerdo. Conferido em 1280×720 e 1920×1080 no rádio (o cartão "147,30" fica livre), no Quadro, na energia e no robô (capturas `r1280.png`, `r1920.png`, `b1920.png`, `f_power.png`, `rob_kb.png`).
- **No Eco (04:12)**, com o rádio em 151,10, nada na tela muda além do objetivo (`shot_e99a.png`, `step_99.png`). Se o Eco da noite 2 é só som, um jogador surdo ou sem som não percebe nada.
  - **Verificado em 15/10:** o Eco da estação existe e dispara na noite 2 (MISSION_01: "3 min sem sinal, luzes piscando"): as luzes das salas piscam (no máximo 3 trocas por segundo; com "reduzir efeitos" elas só escurecem), a barra SINAL do rádio cai a zero, o cabeçalho diz "ECO", as câmeras viram chuvisco e a estática sobe 6 dB. Gravado a 5 e 10 quadros por segundo, no rádio e andando (`dev/out/n2f/eco_radio_seq.png`). Numa captura parada, o quadro pode cair num momento aceso, e foi o que aconteceu no playtest.
  - **Corrigido junto:** o vidro das lâmpadas pendentes e das arandelas continuava aceso com a luz apagada (no piscar do Eco e no apagão). Agora ele apaga e acende com a luz (`bulb_pair.png`).
  - **Falta (decisão do Allan):** a tela do rádio não diz nada próprio do Eco além de "ECO" no cabeçalho e da barra vazia. Uma linha "SEM SINAL — ECO" no log, ou chuvisco na tela do receptor, seria uma feature nova, e não a inventei.
- **Nas configurações**, o interruptor "Mostrar objetivo atual (ajuda)" fica fora da coluna dos outros, porque o rótulo é comprido. Além disso, quem começa pelo "Continuar" (e não pelo "Novo turno") nunca vê a pergunta sobre o objetivo, e ele fica desligado. **Corrigido em 15/10:** o "Continuar" também faz a pergunta, uma vez só, antes de carregar a noite (teste `test_continue_asks_the_objective_question_once`). O interruptor fora da coluna também foi corrigido em 15/10 (uma coluna só para os rótulos das três abas).
- **Na planta elétrica**, ao rolar o texto sobra um pontinho da primeira linha no topo.
- **A Hellem da abertura:** ela fica de fato perto da mesa do mapa (posição "home" em (1,9; −4,0)), mas quase fora da vista: só a mão dela aparece no canto, ao lado do tambor vermelho. Outra sessão está mexendo nesse texto.

### Menores corrigidos em 15/10 (tarde)
1. **Um quadro já manda montar:** o objetivo fica em "Observe a CAM-04" até haver R2, R3 e R4, os quadros que a montagem pede (`data/hints/m03.json`). Com só o R4 (ou R1+R4, R5, R3) ele não pede para montar.
2. **O CONFERIR engolia a chamada:** a chamada nunca se perdia (a lâmpada pisca e o bipe toca até alguém responder), mas as primeiras palavras do Teo passavam nos 2 minutos instantâneos e o log só mostrava "[portadora]". Agora:
   - o resultado da conferência diz "Enquanto as fitas rodavam, o rádio começou a chamar em 151,10: ainda está chamando";
   - sintonizado em 151,10 com o Teo ainda chamando, a chamada que o rádio perdeu chega no log e na legenda (vale também para quem estava em outra frequência).
3. **Cartão novo no meio da corda:** enquanto o jogador não mexeu na parede, o clipe novo entra pelo carimbo (a montagem ingênua do CHAPTER_03); depois do primeiro movimento ou da primeira conferência, entra no fim da corda e nada do que está preso se desloca. O cartão novo ganha uma moldura vermelha que some em 2 s de parede (só conta o tempo em que o jogador está na parede).
4. **Letras dos cartões:** a câmera da parede chegou mais perto (1,45 → 1,2 m; o papel enche a largura da tela), a legenda do cartão passou para IBM Plex Sans 30 (era a fonte de pixel VT323 18), o carimbo para 26 e o ID para 36, em cartões mais altos (400). A legenda do cartão é uma linha própria sem o "CAM-04:" (`sig.R*.card`). Na tela: ~16 px a 1280×720 e ~24 px a 1080p (eram ~9 px). Oito clipes numa corda só se sobrepõem um pouco em vez de sair do papel.
5. **Lista de argumentos:** primeiro o que o jogador deduziu (montagem, análise), depois o resto do mais novo para o mais antigo. A lista continua congelada enquanto está aberta (`a93cc64`).
6. **"NOVO SINAL" sobre o carimbo da CAM-04 ampliada:** os consoles dizem que partes da imagem o HUD não pode cobrir (`Console.hud_keep_clear`). Com a câmera ampliada, a nota vai para a direita do carimbo; se não houver espaço, para baixo dele.
7. **Legenda nos botões do rádio:** a caixa da legenda desce (até ficar logo acima do "[Q] sair") para não encostar nas telas do rádio. Com 4 linhas, ficam ~20 px entre o AGUARDAR e a caixa a 720p.
8. **Menu:** "de onde você parou" passou para uma segunda linha, e a primeira termina antes do console do fundo.
9. **Nota sobre a lâmpada pendente:** a faixa da nota ficou mais escura (0,45 → 0,70), e o texto se lê com o bulbo atrás.
10. **HUD pequeno em 1080p:** a interface era desenhada para 1080p, então em 1080p tinha o mesmo tamanho em pixels de 720p. Agora, de 810 px de altura para cima, ela mantém sua fração da tela: desenha o layout de 1440×810 ampliado (1080p ×1,33, 1440p ×1,78, 4K ×2,67). Abaixo de 810 (720p, Deck) nada muda. Objetivo em 1080p: ~27 px (era 20).
- **Capturas:** `scratchpad/hudfix_m3/dev/out/h3/` (`tl3_*`, `rad3_*`, `cam2_*`/`cam3_*`, `walk2_*`, `menu_*`), apagadas no fim da sessão; as do inspetor ficam em `dev/out/acabamento/`.
- **Inspeção (`inspetor-acabamento`) e correções antes do commit:**
  - com 8 clipes numa corda, os cartões se sobrepunham e escondiam o carimbo e o botão → do vizinho: agora os cartões daquela corda encolhem um pouco, sem sobrepor;
  - a nota "NOVO SINAL" cobria justamente o cartão novo no fim da corda: na parede, ela não cobre a corda de cima (desce para a faixa entre as cordas);
  - a legenda escondia o resultado do CONFERIR e a linha da chamada: por 15 s depois de conferir, a legenda sobe acima do resultado;
  - a chamada repetida do Teo não tinha marca: agora vem com "[ele continua chamando: o que o rádio perdeu]", como as repetições da Hellem;
  - a moldura do cartão novo contava o tempo durante a ida da câmera até a parede: agora conta depois que a câmera chega, dura 3 s, com borda de 8 px;
  - quem só reordenou a corda de cima e salvou perdia a marca de "já mexeu": ao carregar, uma corda fora da ordem dos carimbos conta como arrumada.
  - **Aprovado pelo inspetor:** objetivo do m03, ordem dos argumentos, carimbo da CAM-04 livre, legenda do rádio, menu, faixa sobre a lâmpada e a escala em 1080p (Configurações, pausa, energia, quadro, e o clique real do mouse acertando os botões do rádio em 1080p e 720p).
- **Aberto:**
  - na CAM-04 ampliada, a nota vai para a direita do carimbo e cobre o carimbo da CAM-02 do lado (meio fora da tela); a alternativa seria cobrir o alto da imagem principal;
  - o log do rádio escreve cada fala logo que chega, e a legenda e a voz esperam a fala anterior terminar (até ~3 s de diferença). Isso vale para todas as falas, não é novo;
  - no quadro de sinais, o texto do R2 passa por baixo do cartão A1 (já existia);
  - as impressões dos quadros na parede mostram estantes, não a Rua Aurora (já era assim).

### Ferramenta (corrigido em `dev/human_play.gd`)
- **Pausa automática:** quando outra janela tomava o foco, a noite pausava no meio de um lote (o menu de pausa apareceu às 01:33 na primeira tentativa). Agora o `human_play` marca `Engine.set_meta("human_play")`, e o `PauseMenu.dev_run()` respeita isso.
- **`hold wait_time`** não fazia o tempo correr, porque os consoles leem a tecla em `_input`, que `Input.action_press` não alcança (`step_87.png`). Agora o `hold` também manda o evento da ação.
- **O estado de cada passo** traz a posição e o rumo do robô em coordenadas do túnel.
- **Lição:** use uma pasta de cópia com nome só seu. Outra sessão rodou `git clean` na pasta `clone` no meio da partida.

## O que funcionou
- **A cadeia de 14/10 inteira:**
  - o K1 vem sozinho no painel;
  - o objetivo lista os passos e marca `[x]` cada um;
  - o registrador mostra "OBSERVANDO A PENA 3" com a contagem, e o K2 veio em 12 s;
  - o ANALISAR responde com o cartão e a folha.
- **O experimento a dois** é o melhor momento da noite: pedir pelo interfone, ver duas câmeras apagarem e a CAM-03 continuar, com a fala da Hellem perguntando o que você vê.
- **"SEM ENERGIA — ligue 'Deck de fita (arquivo)' na sala de ENERGIA"**: o jogo diz exatamente o que fazer.
- **A S-49 aparece no painel** depois da etiqueta, e a fala da Hellem ao abrir ("tá rodando com outra coisa") dá arrepio.
- **O Teo** chega bem: o objetivo avisa "perto de 151 MHz", e o log mostra "[portadora perto de 151 MHz]".
- **A fita da linha K** e o relatório do fim, que mostra o caminho não escolhido ("Puxar o fusível na Sala K pararia o próprio retransmissor...").

## Inspeção de acabamento (agente `inspetor-acabamento`)
- **Aprovado:**
  - o rótulo da fita em duas linhas, longe do EJETAR e das bordas do CRT;
  - as linhas curtas nos outros modos do deck;
  - o rodapé do robô inteiro em PT e EN, com só "[Q] sair" nos outros consoles;
  - os objetivos novos fora das telas no rádio, na energia e no robô.
- **Achados e corrigidos no mesmo commit:**
  - o rodapé agora cruza as mãos, então ganhou o contorno do aviso do centro;
  - no deck, o último quadro de uma fita com imagem ficava congelado atrás da transcrição da fita seguinte (aparecia a ponte atrás do texto da linha K). Agora a imagem some no modo transcrição.
- **Aberto:** com o objetivo de 3 linhas, o texto encosta no "147,30" do cartão de frequências preso no canto do foco do rádio. Ainda se lê. A saída mais simples é baixar um pouco o enquadramento do foco do rádio.
- **Capturas:** `dev/out/acabamento/ui_m02/`.

### Inspeção das correções de 15/10
- **Aprovado:** a fala da Hellem sobre o duto (legenda e log do rádio; o duto aparece mesmo à esquerda, a uns 12 m da base); o objetivo compacto não cobre nada em 7 consoles a 1280×720 e 1920×1080; o vidro das lâmpadas apaga e acende no mesmo quadro da luz (5 pendentes e 7 arandelas, no Eco e no apagão).
- **Achados e corrigidos antes do commit:**
  - a nota "NOVO SINAL" ficava presa embaixo, por cima das telas do rádio, depois de sair e voltar ao foco: agora, quando o objetivo troca de canto, ela volta a subir, deslizando, e nunca desce por cima dele;
  - o objetivo trocava de canto num estalo, e ao sair do console a linha inteira voltava por cima do cartão de frequências enquanto a câmera ainda voltava: agora ele aparece no canto novo com um fade de 0,25 s (ao sair, depois de 0,3 s);
  - "ROBÔ" perdia o R sob a moldura do CRT: a telemetria entrou para dentro da curva;
  - no controle, o rodapé dizia "Analógico esquerdo dirigir": agora "(Analógico E) dirigir", no mesmo estilo de "(RB) lâmpada";
  - a linha compacta tinha dois dois-pontos: agora "Siga a linha K (2/3) — O túnel, com o robô: ...";
  - o vidro apagado ficava creme claro no escuro: agora ele fica cinza.
- **Aberto (fora do escopo):** a caixa das notas K8 e K3 tem altura de duas linhas com uma vazia (`Subtitles._place_note`); o halo da névoa volumétrica demora uns 0,4 s a sumir depois que a lâmpada apaga; o tubo da oficina pisca um quadro isolado mesmo fora do Eco; a telemetria do robô é pequena a 1280×720. **Corrigidos em 15/10** (abaixo).

### Correções de acabamento de 15/10 (seis itens abertos)
1. **Caixa das notas com uma linha vazia** (corrigido): o controle nunca encolhia e guardava a altura da primeira quebra, feita na largura da nota anterior. Agora a caixa é recalculada à altura das linhas na largura atual: "Salvo" 1 linha, K8 fora do foco 796×36 (1 linha), sem linha vazia.
2. **"NOVO SINAL" sobre o título do Quadro** (corrigido): num console em foco, a nota vai para o canto de cima à direita, na coluna do objetivo compacto, embaixo dele, com fonte 18 e linhas equilibradas (sem palavra sozinha na segunda linha; a faixa tem a largura do texto). Se a nota já está na tela ao entrar ou sair do foco, ela reaparece no lugar novo com fade, junto com o objetivo; uma nota nova aparece de uma vez. Conferido em 720p e 1080p no rádio, câmeras, Quadro, sensores, mapa, energia, fitas, robô e registrador: não cobre o conteúdo de nenhum (`dev/out/fin6/consoles/sheet.png`, `dev/out/acabamento/fin6/c720`, `c1080`).
3. **Halo da névoa depois da lâmpada apagar** (corrigido): era a reprojeção temporal da névoa volumétrica (0,9). Quando uma luz da sala troca de estado, ela cai para 0,2 e volta a 0,9 em ~0,3 s. O halo some no 2º quadro (antes: ~25 quadros) e acende com 93% no 1º quadro (antes 79%). No pisca-pisca do Eco não apareceu granulado (`dev/out/fin6/lamp_strip.png`).
4. **Tubo da oficina piscando um quadro** (corrigido): era um sorteio por quadro (`randf() < 0.012`), "tubo velho". Saiu: o tubo só pisca com as luzes das salas, no Eco e quando o ENSAIO fala. 0 quadros apagados em 3600 fora do Eco.
5. **Telemetria do robô pequena** (corrigido): fonte 38 (era 24) com contorno, em linhas curtas: estado (nome, bateria, sinal), onde está e o que leva, e uma 3ª linha só enquanto algo passa (CARREGANDO, ELEVADOR). Tudo dentro da curva do CRT, sobre o teto da imagem; o mapa desce conforme a altura do texto.
6. **Interruptor do objetivo fora da coluna** (corrigido): os rótulos das três abas usam uma coluna só, da largura do maior rótulo; o painel não muda de largura ao trocar de aba, e a barra de rolagem dos Controles ganhou folga.

## Commits
- `3320691`: `human_play` não pausa quando outra janela toma o foco, segura ações como eventos e informa onde está o robô.
- `4e74705`: objetivos depois da decisão, status da Hellem segurando o B, rótulo da fita fora do EJETAR (sem quadro congelado atrás da transcrição) e teclas do robô no rodapé.

**Testes:** `tools/run_tests.sh` dá 419 de 423. As 4 falhas também aparecem sem as minhas mudanças:
- `test_chapter_two_station_layout` e `test_continue_builds_the_saved_nights_station`, ambos sobre o diário de obras ("works log") na mesa;
- `test_robot_finds_sala_k_and_the_loop_tape` e `test_robot_turns_the_valve`, sobre o robô dirigindo até o alvo.

Elas vêm de edições em andamento de outras sessões em `station.gd` e `robot_body.gd`.


---

# Noite 3 — jogada inteira "como pessoa"

_15/10/2026, de madrugada. O Claude jogou a **noite 3 (m03, "A Cidade Impossível")** pela tela, com o `dev/human_play.gd`, decidindo só pelo que aparecia. Ninguém tinha jogado a noite 3 pela interface antes._

**Como comecei:** numa cópia APFS só minha (`scratchpad/n3play_q7k`), com pasta de dados própria (`DEAD AIR humanplay n3`) e o `campaign.json` do fim da noite 2 do playtest de ontem (`_next: m03`, Teo ouvido 3 vezes, linha K isolada). O menu ofereceu **CONTINUAR · Noite 3 — A Cidade Impossível**, e entrei por ali.

**Antes de jogar, o jogo não abria.** No `origin` de então, `player.gd` e `robot_console.gd` não compilavam: duas partes do commit `4e74705` tinham caído dentro da função errada. O menu nem carregava. Corrigido em `b5f6774` (veja abaixo).

**Joguei duas vezes:**
1. **Pelo viaduto** (convencer o Teo): desfecho **A VOLTA PELO VIADUTO**, 13 de 13 sinais, montagem fechada, gaveta 214 aberta, a Hellem viu a outra Hellem.
2. **Pelo bonde, desarmando a SE-07** ("Repetir esta noite"): desfecho **O ENSAIO** (incêndio). Desarmei a SE-07 tarde demais (problema 2).

Capturas em `dev/out/playtest03/n3/` (pasta ignorada pelo git). Prefixo `a`/`b` = primeira partida, `c` = segunda, `v` = verificação das correções.

## Linha do tempo (1ª partida)

| Relógio do jogo | O que fiz | O que vi |
|---|---|---|
| 02:20 | Menu → Continuar | Cartela "CAPÍTULO 3 · A CIDADE IMPOSSÍVEL · Dia 5 · 02:20" (`a02_cartela.png`). Abertura: "Em 151,10, alguém vai chamar." Objetivo: "Observe a CAM-04 (banco de câmeras, tela da esquerda)" (`a03_abertura.png`). |
| 02:20 | Banco de câmeras | O primeiro quadro (R4, bonde em chamas) entra em 3 s, e o objetivo **já manda montar a linha do tempo** (`a06_um_quadro_ja_manda_montar.png`). |
| 02:21 | Cliquei na tela da CAM-04 | Ela amplia. A rua pula entre "agora" e a outra versão; o carimbo muda junto. A Hellem: "Quem era aquela, passando pelo bonde?" (`a08_cam04_ampliada_r5.png`). |
| 02:23 | Esperei na CAM-04 | Os 5 quadros (R1–R5) em ~3 min de jogo. |
| 02:24 | Parede da linha do tempo | Cópias impressas na corda "ESTA NOITE". Pus R1→R5 em ordem de causa, todos em cima, e CONFERI: **"Não fecha: 4 peça(s) fora do lugar."** (`a18_nao_fecha_4.png`). Entendi que a outra versão vai embaixo. |
| 02:26 | Rádio | O Teo chamou **durante** os 2 minutos do CONFERIR. Sintonizei 144,10 → 151,10 (14 cliques em ">>") e respondi. Ele conta o plano (03:30, bonde 12, metrô Aurora) (`a23_teo_atendido.png`). |
| 02:28 | Parede de novo | O cartão A3 (fala do Teo) tinha entrado na corda de cima, e meu clique o mandou para baixo sem querer (`a26_a3_entrou_e_desceu.png`). Corrigi, desci R2–R5 e CONFERI: **"A montagem fecha"**, T1 e T2 (`a30_montagem_fecha.png`). |
| 02:31 | Rádio → MUDAR O PLANO → Pátio e viaduto | Tentei primeiro com R4 sozinho: "Em qual eu acredito?". Com T1: "...Somos nós. Naquela imagem." **O objetivo continuou "Tire o fio... ou convença o Teo"** (problema 1, `b04_viaduto_aceito_objetivo_igual.png`). |
| 02:32 | Interfone: plantas da tração | A Hellem acha A0 e a gaveta de 213 turnos (`b07_gaveta_214.png`). |
| 02:44–02:52 | [T] no rádio | SE-07 religou sozinha (A1); o Teo: "as luzes do bonde acenderam" (A2). Conferi de novo: T3. |
| 03:07 | Interfone: olhar a CAM-04 | "Esse casaco é meu... Eu não tenho cicatriz." Arrepia. |
| 03:09 | Comandos de campo → portão das ambulâncias | "Portão... ABERTO" (`b18_portao_aberto.png`). |
| 03:30 | Banco de câmeras | O Teo: "Estamos indo. Olha a gente nessa câmera." Objetivo: "Acompanhe pela CAM-04". **A CAM-04 mostra a rua vazia**: eles foram pelo pátio (problema 3, `b21_acompanhe_cam04_rua_vazia.png`). |
| 03:49 | — | "Descemos pela entrada do viaduto. Todos nós." |
| 04:12 | Eco | As câmeras viram chuvisco branco (`b22_eco.png`). |
| 04:14 | Fim | **A VOLTA PELO VIADUTO**, 13 de 13 sinais (`b23_fim_viaduto.png`, `b24_fim_viaduto_relatorio.png`). |

**Tempo:** da abertura à montagem fechada, ~10 min de jogo e ~6 min reais. A noite inteira, uns 30 min reais, a maior parte segurando [T].

**2ª partida (pelo bonde):** montagem (02:26), Teo atendido, sala de ENERGIA → desliguei a CAM-03 para ter 2 U livres (`c42_energia_corta_cam03.png`). Nos comandos de campo, esperei o Teo. Quando ele disse **"No bonde. O Caio já enfiou a barra na porta."**, mandei o pulso da SE-07. O arco veio antes de o pulso terminar (`c52_se07_tarde.png`): **O ENSAIO**, "O Teo trouxe nove pessoas de volta" (`c55_fim_ensaio.png`, `c56_fim_ensaio_relatorio.png`).

## Problemas, por ordem de peso

### 0. O jogo não abria (corrigido, `b5f6774`)
- O commit `4e74705` (correções da noite 2) pôs o contorno do aviso "[Q] sair" dentro de `_unhandled_input` do `player.gd` e o `controls_hint()` no meio do `match` de `_target_point` do `robot_console.gd`.
- `Player` e `RobotConsole` não compilavam, e o menu principal também falhava. Qualquer pessoa que baixasse o `origin` não conseguiria jogar.
- **Correção:** só movi as linhas para o lugar certo.

### 1. Depois de convencer o Teo, o objetivo continuava "decida" (corrigido)
- O Teo aceitou o viaduto às 02:31 e, até 03:30, o canto seguia mandando desarmar a SE-07 ou convencer o Teo. É o mesmo caso do problema 2 da noite 2.
- **Correção** (`data/hints/m03.json`, chaves em `data/i18n/ui.csv`):
  - `obj.m03.plan_viaduto`: o Teo vai pelo pátio e pelo viaduto, e o portão está fechado: abra-o nos comandos de campo antes de eles saírem, às 03:30, ou eles perdem tempo arrombando;
  - `obj.m03.plan_viaduto_open`: o mesmo com o portão já aberto, e "espere perto do rádio (segure [T])";
  - `obj.m03.plan_ficar`: o grupo fica no subsolo, não falta decidir nada.
- Verificado na tela (`v06_viaduto_aceito.png`, `v07_viaduto_portao_fechado.png`, `v08_viaduto_portao_aberto.png`).

### 2. "Desarme quando eles chegarem lá" faz o jogador perder (corrigido: texto, tempo e relatório)
- O objetivo dizia "Tire o fio do caminho deles **quando eles chegarem lá**". Fiz isso: mandei o pulso quando o Teo disse "No bonde". O arco veio antes.
- **Por quê:** o arco cai no meio do trecho do bonde (1,5 min de jogo depois de "No bonde"), e o pulso da SE-07 leva 1 min de jogo (30 s reais). Sobram uns 30 s de jogo, cerca de 15 s reais, só se o jogador já estiver nos comandos de campo com 2 U livres. Eu perdi por alguns segundos.
- A janela boa é larga: de "Estamos indo" (03:30) até ~03:31:30 o desarme segura, porque a SE-07 só religa 10 min depois. Mas nada dizia isso.
- **Correção:** `obj.m03.decide` agora diz "Desarme a SE-07 (comandos de campo) **quando o Teo avisar que estão saindo**: o pulso de 30 s a desarma e ela religa sozinha 10 min depois. Ou convença o Teo..." (`v05_decidir_novo.png`). Os "30 s" são os mesmos que a tela dos comandos de campo mostra.
- **Decisão do Allan (aprovada em 15/10, feita):**
  - o arco foi para o fim do trecho do bonde (`hazard.at` 0,5 → 0,8, `data/missions/m03/routes.json`): cai às 03:33:54, e um pulso mandado até ~50 s de jogo depois de "No bonde" ainda chega antes. Desarmar cedo demais continua falhando (a SE-07 religa 10 min depois), então a dedução da montagem ainda conta;
  - quando o pulso chega depois do arco, o relatório diz "Você desarmou a SE-07 às 03:34; o arco veio antes, às 03:33." (hora real, PT-BR e EN) e, em "Havia outro jeito", "desarme quando o Teo avisar que estão saindo...". Os fatos `se07.tripped_at` e `aurora.arc_at` são carimbados pela simulação, e o relatório preenche `{fact:...}`.
  - Testes: desarmar na fala "No bonde" (+20 s) leva ao desfecho PELO BONDE; desarmar tarde dá O ENSAIO com as duas horas no relatório; desarmar às 03:00 mantém o relatório normal.

### 3. "Acompanhe pela CAM-04" com o grupo indo pelo pátio (corrigido)
- No caminho do viaduto, o Teo dizia "Olha a gente nessa câmera" e o objetivo mandava acompanhar pela CAM-04, que só mostra a Rua Aurora. Fiquei olhando a rua vazia por 20 minutos (`b21_acompanhe_cam04_rua_vazia.png`).
- Se o grupo esperava o sinal no plano do viaduto, às 03:50 o Teo dizia "Vamos **pelo bonde**" e ia pelo viaduto.
- **Correção:**
  - falas novas `m03.teo.leaving_yard` ("Estamos indo. Pelos fundos, pelo pátio. A sua câmera não vai ver a gente agora.") e `m03.teo.leaving_late_yard` ("Não dá pra esperar mais. Vamos pelo pátio."), escolhidas em `data/missions/m03/events.json` pelo plano;
  - objetivo `obj.m03.follow_yard`: "O grupo do Teo saiu pelo pátio. A CAM-04 só mostra a Rua Aurora: acompanhe pelo rádio, em 151,10." Vi na tela na primeira verificação (antes do rebase). A fala nova saiu como legenda às 03:30.
- **Dublagem:** as duas falas novas ainda não têm voz (o jogo usa o murmúrio do rádio).

### 4. Menores (a maioria corrigida em 15/10; veja abaixo)
- **(Corrigido)** **Um quadro já manda montar:** com só o R4, o objetivo pula para "Na parede da linha do tempo...". Com um quadro só não há o que ordenar. Sugestão: "Observe a CAM-04 até ter os quadros" até haver R2–R4, como o `obj.m03.watch` já faz pela metade.
- **(Corrigido)** **O CONFERIR (2 min) engole a chamada do Teo:** às 02:26 ele chamou durante a conferência, e o log mostrou só "[portadora perto de 151 MHz]". O objetivo avisou, então não travou.
- **(Corrigido)** **Cartão novo entra no meio da corda:** o A3 (02:27) entrou na posição 2 da corda de cima enquanto eu estava no rádio, e os botões se deslocaram. Voltei à parede e cliquei "⇅" onde antes estava o R2: desci o A3 sem querer (`a26_a3_entrou_e_desceu.png`). Sugestão: um destaque de 1–2 s no cartão novo.
- **(Corrigido)** **Letras pequenas nos cartões:** a legenda e o carimbo dos cartões da parede têm ~9 px a 1280×720 (`a16z_legendas_pequenas.png`). Dá para ler de perto, mas cansa. Clicar num cartão não amplia, como acontece na CAM-04.
- **A legenda cobre o resultado da conferência:** a fala da Hellem sobre o T1 tapa "A montagem fecha" e as deduções no rodapé da parede (`a29_legenda_cobre_resultado.png`). Some depois de ~8 s.
- **(Corrigido)** **A lista de argumentos do rádio é comprida:** o T1, que é a prova que convence, fica no fim, abaixo de A3, R1–R5. É preciso rolar (`b03_lista_rolada_t1.png`). Sugestão: deduções (T*) primeiro.
- **Sintonia:** a noite começa em 144,10, e o Teo está em 151,10: são 14 cliques em ">>" a cada noite.
- **Segurar [T] para quando alguém fala**, e é preciso soltar e apertar de novo. Está certo (nada se perde), mas o jogador pode achar que o [T] parou de funcionar.
- **(Corrigido)** **No menu**, "Noite 3 — A Cidade Impossível, de onde você parou" passa por cima do console do fundo (`b01_menu_continuar_sobre_console.png`).
- **A CAM-04 "agora"**: uma silhueta clara na calçada esquerda aparece em alguns quadros da versão de agora (`a08b_cam04_agora.png`). Pode ser resto do quadro R5; vale olhar de perto.
- **O relatório "Havia outro jeito: Com a SE-07..."** tem maiúscula depois dos dois-pontos.
- **Já visto por outra sessão (não mexi):** o objetivo de 3–4 linhas cobria o título da parede e o cartão de frequências no foco do rádio (`a16_parede_objetivo_sobre_titulo.png`). O `964484b` passou o objetivo para o canto superior direito nos consoles, e o título da parede ficou livre (`v03_parede_titulo_livre.png`).

### Ferramenta (corrigido em `dev/human_play.gd`)
- **`scroll` não rolava as telas dos consoles**, porque elas acham o que está sob a roda pelo cursor real. Agora o `scroll` empresta o cursor, como o `click` (`a36_lista_nao_rola_ferramenta.png` → `b03_lista_rolada_t1.png`). Para continuar, salvei com F5, reabri o jogo e entrei de novo pelo Continuar.
- **Lição:** o `drag` também não arrasta barras de rolagem (o movimento vai sem botão apertado). Ainda não corrigido.

## O que funcionou
- **A CAM-04 é o melhor momento da noite:** clicar amplia, o bonde queima e desqueima, a Hellem reage ao R5. Os 5 quadros vêm em ~3 min, e o carimbo de cada um conta a história.
- **"Não fecha: 4 peças fora do lugar"** ensina sem entregar. Na segunda conferência, a montagem fechou e veio a fala da Hellem ("Eles ficam trancados do lado de fora às quatro e doze").
- **O Teo contesta prova solta** ("Em qual eu acredito?") e cede com a montagem ("Aquela é a jaqueta do Caio"). Funciona como o CHAPTER_03 pede.
- **Hellem:** a gaveta com 213 turnos e "Eu não tenho cicatriz" são fortes.
- **Os comandos de campo** dizem quanto está livre, quando a SE-07 religou e onde cortar carga ("sala de ENERGIA").
- **O Eco** se vê: as câmeras viram chuvisco branco.
- **Os dois desfechos** têm texto próprio e mostram o caminho não escolhido.

## Inspeção de acabamento
- O agente `inspetor-acabamento` olhou a primeira versão dos textos, antes do rebase sobre o `964484b`, e parou no meio quando a base mudou. Ele achou, e eu corrigi:
  - o objetivo dizia "pulso leva um minuto" e a tela dizia "pulso 30s": agora os dois dizem 30 s;
  - o "decidir" tinha 5 linhas e quase encostava nas telas do rádio: encurtei para 4;
  - o `plan_viaduto` mandava "abra o portão" e "fique perto do rádio" juntos: ficou só o portão, com "antes de eles saírem";
  - o "Não falta decidir nada" virou "Não há mais nada a decidir".
- **Recapturei depois do rebase** (objetivo no canto direito nos consoles):
  - na CAM-04 ampliada, o objetivo não cobre a imagem (`v02_cam04_objetivo_no_canto_direito.png`);
  - no rádio, o "decidir" termina em y≈110, longe das telas (`v05_decidir_novo.png`);
  - nos comandos de campo, longe do monitor (`v07`, `v08`).
- **Aberto:**
  - não vi o texto em EN na tela (o tamanho é parecido com o PT);
  - o aviso "NOVO SINAL: R3 — ..." fica bem em cima do carimbo do quadro ampliado da CAM-04, justo a pista de tempo (`v02`);
  - a legenda de 4 linhas encosta nos botões de baixo das telas do rádio (a caixa começa logo abaixo de "AGUARDAR").

## Commits
- `b5f6774`: o jogo volta a compilar (`player.gd`, `robot_console.gd`).
- `5b91565`: o `scroll` do `human_play` rola as telas dos consoles.
- `b68ac09`: objetivos e falas do plano do viaduto e do plano de ficar, e o "decidir" com a hora certa de desarmar a SE-07. Inclui 3 testes novos em `tests/scenarios/test_m03_impossible_city.gd`.

**Testes:** numa cópia limpa do `origin` (`13b1b14`) com as minhas mudanças, `tools/run_tests.sh` dá 421 de 422. A falha que sobra, `test_bulbs_go_dark_with_their_light` (`test_station_m02.gd`), também aparece sem as minhas mudanças. Ela passa sozinha e falha junto com o resto do arquivo, então depende da ordem dos testes.


---

# Mais coisas chatas (auditoria de 15/10)

_15/10/2026. Sem jogar as noites do começo ao fim: li o código e os dados das 5 noites e dos menus, medi distâncias, tempos de leitura e tamanhos de letra, e conferi se cada ação recusada responde na tela. Ficaram de fora o que outras sessões estão fazendo agora (espera do relógio, cartões e conferência da noite 3, arco da SE-07, porta K-49, CAM-02, noite 4, túnel e direção do robô)._

## Corrigido (commit `a40523e`)

1. **Sintonizar o rádio era clicar 14 vezes, toda noite.** A noite começa em 144,10, e o Teo está em 151,10: 14 cliques em ">>" na noite 3, de novo na 5. **Corrigido:** no fim da fileira de sintonia há um botão que diz para onde vai ("→ 147,30"). Um clique leva à próxima estação conhecida (as duas do cartão na parede, e a do Teo depois que ele foi ouvido ou chamou). Se alguém está chamando, o botão vai direto para essa frequência. A busca do Teo na noite 2 continua sendo achada pelo jogador: a 151,10 só entra na memória depois que ele é ouvido. Teste `test_memory_button_goes_to_the_next_known_station`; captura `dev/out/chato/radio720.png` (na cópia de teste).
2. **Noite 5: o objetivo só dizia o que fazer para cada final às 03:50.** Às 03:50 sobram 22 min de jogo até o Eco, e só a descida da Hellem ao laboratório (sem robô) leva 25 min. Quem esperava o objetivo já tinha perdido o final "Silêncio". **Corrigido:** o objetivo "Antes das 04:12: corte a linha K em todos os pontos... ou..." aparece às 03:20 (52 min antes do Eco) e agora diz também que a transmissão precisa do ENSAIO derrubado no rádio com provas (antes não dizia, e a transmissão falha com o ENSAIO forte). Teste `test_the_last_night_tells_the_endings_in_time`.
3. **Avisos sumiam antes de dar para ler.** Toda nota tinha tempo fixo: a abertura de cada noite 7 s para 23–32 palavras; "o disjuntor desarmou: desligue algo e rearme na sala de ENERGIA" 3 s; 26 das 47 falas de portas e travas 4 s para 11–27 palavras (a do registrador pedia 8,7 s). **Corrigido:** uma nota fica no mínimo 1 s + 1 s para cada 3,5 palavras; as curtas ("Salvo") continuam como eram. Teste `test_a_note_stays_long_enough_to_read`.
4. **Legendas longas cortadas em 12 s.** As confissões da Hellem (noites 4 e 5), a gaveta 214 e o plano do Teo têm 240–260 letras e pediam 16–17,5 s; sem dublagem gravada, ficavam 12 s, e o log do rádio é pequeno demais para reler. **Corrigido:** o teto passou a 18 s.
5. **A alavanca do disjuntor geral não respondia nada** quando o disjuntor já estava ligado (o aviso "Disjuntor geral" aparece sempre). **Corrigido:** ela diz "O disjuntor geral está ligado: não há nada para rearmar." Teste `test_the_breaker_lever_says_it_is_already_on`.
6. **"TEO: COMO ESTÁ A RUA?" durante o Eco** só fazia um bipe (nada passa no Eco). **Corrigido:** o botão fica apagado no Eco, como os outros do Teo.
7. **No menu de pausa, um objetivo longo empurrava "Sair para o menu" para fora da tela** em 1280×720 (os "decida" das noites 2 e 3 têm 5–6 linhas). **Corrigido:** o objetivo fica à esquerda dos botões, não em cima; nas Configurações ele some para dar a largura ao painel. Capturas `dev/out/chato/pause720_pt_BR.png` e `pause720_en.png`.

### Inspeção de acabamento das correções (15/10, depois de `de22d92`)
O agente `inspetor-acabamento` olhou o botão do rádio, a pausa e o tempo das notas (capturas a 720p e 1080p, PT e EN). **Aprovado:** o botão cabe na curva do CRT, no mesmo estilo de << < > >>; a pausa com o objetivo mais longo (`obj.m03.decide`, `obj.m05.choose`) deixa "Sair para o menu" inteiro; nas Configurações o objetivo some e as abas cabem; as aberturas de capítulo ficam 7,6–9,9 s sem empilhar. **Reprovado e corrigido:**
- o número e o sinal saltavam 7 MHz no quadro do clique, antes de a mão chegar ao botão de sintonia (que girava 216° em ~0,1 s): agora a mão vai primeiro (0,25 s) e o mostrador varre a 30 MHz/s, passando pela estática;
- com o Teo chamando, o botão ficava indo e voltando entre 151,10 e 152,40: apertado de novo onde parou, ele segue a lista inteira;
- o texto do botão podia mudar embaixo do cursor (quando alguém começa a chamar): um clique nos 0,5 s depois da troca é ignorado, como nas linhas da tela da direita;
- a mesma nota repetida (cinco puxadas na alavanca) enfileirava 20 s da mesma frase: agora só renova o tempo;
- o manual a 720p (já era assim antes): o papel de 760 px cortava o número da página e os botões Anterior/Próxima/Fechar; agora o papel cabe na tela e o texto rola.

**Aberto (menor, antes desta mudança):** o log do rádio continua mostrando "[portadora perto de 151 MHz]" depois de sintonizado em 151,10; o botão de sintonia parece oscilar um pouco no próprio eixo num giro grande (conferir o pivô `tuning_knob` com `dev/articulate`); a mão no botão só foi medida em números (os braços não aparecem numa câmera externa).

## Recomendado (maior, ou decisão do Allan)

- **Letra pequena nas superfícies de dedução (o mais importante).** Medido pela distância da câmera em foco e a resolução das telas: no Quadro, o corpo dos cartões dá ~10 px na tela em 720p, as notas de conflito ~8,5 px; na parede da linha do tempo, ~8 px; no papel do registrador, ~9 px. É onde o jogo acontece. Sugestão: um "aproximar" no Quadro e na parede (como o clique na câmera), ou subir a fonte dos cartões em 30–40%.
- **"Repetir esta noite" recomeça a noite inteira** (36 a 82 min reais até o Eco), com a cartela e a abertura de novo, e o salvamento automático é só por tempo (a cada ~2,5 min reais), sem um antes das decisões. Sugestão: um autosave no começo da noite e outro antes de cada decisão grande (portão da noite 1, S-49/fusível, plano do Teo, os finais da noite 5), e "Repetir a partir da decisão" no fim.
- **Ida e volta até a sala de energia.** Toda noite começa com 0 a 2 U livres, e só o painel de energia desliga cargas e rearma o disjuntor (os comandos de campo só ligam as cargas da noite). Por isso o elevador da noite 1, a SE-07 da noite 3 e o amplificador da noite 5 obrigam a ir e voltar 17 m (~10 s andando) na hora apertada; na noite 2, cada carga fantasma derruba o disjuntor e manda o jogador à energia. Sugestão: os comandos de campo desligarem qualquer carga (rearmar continua no painel), ou 1 U a mais em cada noite.
- **Robô sem interfone** (noite 4 e 5): todo pedido à Hellem e toda chamada do Teo custam ir do robô ao rádio e voltar (~35 m). Fica para a sessão da noite 4.
- **As fitas não pulam:** a transcrição aparece a 14 letras/s e o sinal só conta no fim (15–20 s por fita). Na primeira vez é o clima; ao repetir a noite, é espera. Sugestão: na segunda vez, mostrar o texto inteiro de uma vez.
- **A cartela do capítulo (4,2 s) não pula**, nem ao repetir a noite. Sugestão: pular com qualquer tecla depois da primeira vez.
- **Documentos longos em 720p:** a primeira prancheta (104 palavras) tem metade abaixo da dobra, e o único sinal é a barra de rolagem. Sugestão: uma seta "▼ continua" quando há mais texto.
- **Menores:** as setas ←/→ da parede da linha do tempo não dizem nada nas pontas (noite 3, outra sessão); "Tô indo." quando a Hellem já está no painel (precisa de fala nova e dublagem); fechar as Configurações recarrega o menu com o fade de 3 s.

## O que conferi e está bem
- Quase toda recusa da Simulação já tem resposta na tela: botão apagado com o motivo, linha no log, nota ou fala (disjuntor travado, carga demais, tarefa ocupada, Hellem dormindo, fora de sintonia, prova já tentada, fita sem energia).
- Entrar e sair de um console leva 0,45 s e pode ser interrompido; documentos abrem em 0,28 s e pausam o jogo; nada força tempo de leitura.
- Andar é pouco do tempo da noite (35 a 125 s andando por noite; correndo, metade).

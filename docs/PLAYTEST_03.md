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

### 1. Achar o duto da Sala K com o robô é difícil demais (corrigido, 15/10)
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
- **Corrigido depois (sessão do robô, 15/10): o cabo K e a planta do túnel.**
  - **O cabo K na parede oeste, toda noite** (`scripts/robot/k_cable.gd`):
    - um cabo preto de 24 mm desce da laje no canto da escotilha e corre a 1,05 m pela parede até o batente do duto;
    - sai da laje por um prensa-cabo (flange no teto, porca sextavada);
    - vira para dentro do duto sob uma tampa de canto de chapa (um cabo de chumbo não dobra no raio da aresta) e, na Sala K, sob outra, segue um palmo e sobe até uma caixa de passagem com tampa de 4 parafusos encostada no teto, onde chega o cano do cabo do rack;
    - braçadeiras de meia-cana assentadas na parede a cada 0,8 m no máximo, uma a 3,5 cm de cada ponta das tampas;
    - plaquetas de latão gasto com um "K" em relevo a cada ~3 m, a primeira ao lado da base, penduradas por um gancho de arame aberto por cima do cabo;
    - não tem marcador flutuando: quem segue o cabo com o farol chega ao duto. Ele aparece também na visão noturna.
  - **A planta do túnel no console do robô** (como no Duskers):
    - fica no canto direito da imagem, embaixo da telemetria, sem painel por trás (só as linhas, com borda escura), e se desenha conforme o robô passa ou ilumina (nunca através da parede);
    - mostra o "você está aqui" com o rumo, o cabo K tracejado colado à parede, o "K" do duto depois de visto, a base (quadrado com X) e, tracejados fracos, os lados abertos para o que ainda não foi visto;
    - nunca fica menor que 16 px por metro: num trecho grande, segue o robô;
    - sem sinal, deixa o robô no último lugar que o vídeo mostrou e não aprende nada;
    - cabe na curva da tela a 1280×720 e a 1920×1080.
  - Testes: `tests/integration/test_k_cable_and_plan.gd`. Ferramenta de captura: `dev/robot_route.tscn`, que dirige o robô pelo console como um jogador.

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


---

# Noite 4 — jogada inteira "como pessoa"

_15/10/2026. O Claude jogou a **noite 4 (m04, "Fora de Alcance")** pela tela, com o `dev/human_play.gd`, decidindo só pelo que aparecia. Ninguém tinha jogado a noite 4 pela interface antes. O centro da noite é dirigir o robô pela Linha K até o laboratório 49/K._

**Como comecei:** numa cópia limpa do `origin` (`0c77340`), só minha (`scratchpad/n4play_x7q`), com pasta de dados própria (`DEAD AIR humanplay n4`) e um `campaign.json` dizendo que as noites 1 a 3 tinham terminado: noite 3 pelo viaduto, confiança 60, gaveta 214 aberta, a Hellem viu a outra Hellem. O menu ofereceu **CONTINUAR · Noite 4**, e entrei por ali.

**Joguei duas vezes** (o Allan mandou parar depois disso; não joguei outras variações, como as células K ou a fita-mestra trazida para casa):
1. **Partida A** (sem pedir nada à Hellem antes, com um desvio pelo túnel sul da planta): a bateria do robô acabou a 9 m da porta do laboratório. Desfecho **FORA DE ALCANCE**, 3 de 7 sinais.
2. **Partida B** ("Repetir esta noite"; primeiro a porta K-49 e a antena pela Hellem, sem desvio): o robô chegou ao laboratório, o vídeo passou pela corrente e caiu no deck, e a Hellem confessou. O robô ficou lá embaixo. Desfecho **GRAVADO**, 5 de 7 sinais.

Capturas em `dev/out/playtest03/n4/` (pasta ignorada pelo git). As capturas da inspeção estão em `acabamento/`. Prefixo `a`/`b` = partida A (antes e depois de reabrir o jogo), `c` = partida B; `shot_*` são capturas no meio de um lote; `zoom_*` são recortes ampliados.

## Linha do tempo

**Partida A**

| Relógio do jogo | O que fiz | O que vi |
|---|---|---|
| 02:50 | Menu → Continuar → "Mostrar objetivo" | Abertura. P1 (a planta). A Hellem: "reli a pasta K... termina numa sala marcada 'LAB'. O robô conseguiria chegar lá." Objetivo: "Mande o robô para baixo: elevador da oficina, túnel de serviço, o duto até a Sala K, a rampa na parede sul dela." (`shot_n4a.png`, `astep_4.png`) |
| 02:58 | Oficina → console do robô → elevador → túnel | O duto à esquerda, a uns 12 m, achei sem dificuldade. Na Sala K, a rampa na parede sul (`astep_14.png`, `astep_23.png`). |
| 03:00 | Desci a rampa | Objetivo: "Na galeria o sinal morre rápido. Deixe repetidores ([G]) onde os túneis viram; o mapa no canto mostra o alcance de cada um." (`astep_25.png`) |
| 03:05 | Saí do robô para o rádio | O Teo chama da plataforma da Aurora. 14 cliques em ">>" até 151,10, respondi. Pelo interfone, pedi à Hellem para cortar a porta K-49 (`astep_47.png`, `astep_49.png`). |
| 03:09 | Primeiro repetidor no 2º cruzamento | SINAL 39%. O texto da telemetria quase some no chuvisco (`zoom_telemetria_ruido_a53.png`). |
| 03:10:41 | Segui pelo túnel sul (o caminho da planta) | A Hellem: "A bateria do robô está abaixo de um terço. Se você quer ele de volta, dá meia-volta logo." (`bstep_3.png`) |
| 03:10:56 | Fim do túnel sul | Entulho. **NOVO SINAL X1** e "CONFLITO no quadro: Caminho até o laboratório". Objetivo: "O túnel sul da planta está bloqueado. Ache o caminho que a planta não mostra." (`bstep_4.png`, `bstep_5.png`) |
| 03:11:23 | (dirigindo de volta) | A porta K-49 abre, e a Hellem: "Ai—! ...Uma lasca de escória. ...Face esquerda. Igual à mulher da câmera." Arrepia (`bstep_6.png`). |
| 03:12:46 | 2º cruzamento → oeste | **X2**, a galeria que não está na planta (`bstep_11.png`). Repetidores 2 e 3 nos dois cantos. |
| 03:14:59 | A 9 m do laboratório | **BATERIA ESGOTADA** (`bstep_18.png`). |
| 04:12 | [T] até o Eco | A tela do robô vira chuvisco branco (`bstep_22.png`). |
| 04:14 | Fim | **FORA DE ALCANCE**, 3 de 7. "Havia outro jeito: A planta da galeria está errada..." — isso eu já sabia (problema 4, `bstep_23.png`, `bstep_24.png`). |

**Partida B**

| Relógio do jogo | O que fiz | O que vi |
|---|---|---|
| 02:50 | Rádio → interfone: "Cortar as soldas da porta K-49 (Arquivo) com o maçarico (81 s)" | "O maçarico está na oficina. Me dá uns minutos com aquela porta." (`cstep_27.png`) |
| 02:53 | Porta aberta, cicatriz → "Descer a antena comprida pelo poço da K-49" | (`cstep_29.png`) |
| 02:55 | Robô a caminho | "A antena desceu pelo poço... O robô deve ouvir a gente bem forte no pé da rampa agora." No pé da rampa, SINAL 95% (`cstep_39.png`). |
| 03:02–03:04 | Repetidores no 2º cruzamento, na virada para o sul e no canto do fim | SINAL 52% a partir do primeiro repetidor, **e fica em 52% até o laboratório** (problema 6). X2 às 03:03. |
| 03:05 | — | O Teo chama no meio da galeria; o objetivo do canto vira "O Teo está chamando" até eu responder (`cstep_62.png`). |
| 03:06:46 | Laboratório, com 28% de bateria | A Hellem: "É ali. É o laboratório. Tem um console lá dentro. Parece o nosso." (`cstep_69.png`) |
| 03:07:22 | [E] olhar o console | **L1** (`cstep_73.png`). |
| 03:08 | Rádio: respondi ao Teo; "Contar à Hellem o que você sabe (a fita, a gaveta)" | Confiança 60 → 70. "E você está me contando antes de qualquer coisa te obrigar. ...Obrigada." (`cstep_76.png`, `cstep_77.png`) |
| 03:09 | Energia: desliguei a CAM-02 e liguei o deck | Quadro cheio (12 de 12 U), então troquei uma câmera pelo deck (`cstep_81.png`, `cstep_82.png`). |
| 03:10–03:11 | Robô até o projetor, no carrinho | **Nenhum "[E]" perto do projetor.** O "[E] ligar o projetor" só aparece de frente para a parede da tela, com o projetor nas costas do robô (problema 1, `cstep_88.png`, `cstep_89.png`, `cstep_93.png`). |
| 03:11–03:13 | Os slides na parede, pela câmera do robô | "VÍDEO DO LAB → RK-7" com a porcentagem; "Rodar a gravação algumas horas à frente..."; "Responsável técnico: Rafa". **L2**, e logo depois **H1**: a Hellem confessa o D1 23:47 (`shot_c95a.png`, `shot_c96b.png`, `cstep_96.png`). |
| 03:13 | [R] voltar | O robô volta de ré pelo próprio rastro. A bateria zera às ~03:30, **e ele continua andando** (problema 2, `cstep_99.png`: "BATERIA ESGOTADA" com BASE 67 m; às 04:14 estava a 41 m). |
| 04:14 | Fim | **GRAVADO**, 5 de 7. "A Hellem ficou e contou o que aconteceu às 23:47." (`cstep_101.png`, `cstep_102.png`) |

**Tempo:** na partida B, da abertura ao vídeo gravado foram ~23 min de jogo (02:50 → 03:13), uns 25 min reais. Depois sobra 1 hora de jogo segurando [T].

## Problemas, por ordem de peso

### 1. O projetor não respondia perto do projetor (corrigido)
- O "[E] ligar o projetor" ficava num ponto vazio em frente à parede da tela, a 3,8 m do projetor. Cheguei com o robô a ~1,5 m do carrinho do projetor e nada apareceu (`cstep_88.png`, `cstep_89.png`). Só achei o ponto andando a esmo, de frente para a parede branca e com o projetor atrás (`cstep_93.png`). O braço então "ligou o projetor" tocando a parede vazia (`cstep_94.png`).
- **Por quê:** em `data/missions/m04/mission.json`, o alvo `lab_projector` ainda estava no lugar antigo (z −131,2). O carrinho e o projetor foram para z −127,4 em `line_k_set.gd` e o alvo não acompanhou (assim desde `d34fe57`).
- **Correção (só em dados):** o alvo agora fica no carrinho do projetor, na beira norte, `[-12.4, -1.94, -127.14]`. O "[E] ligar o projetor" aparece quando o robô chega ao projetor que o jogador vê. O teste que já existia (`test_lab_targets_are_reachable_by_the_robot`: o robô de frente a 1,2 m, com espaço livre) passa no lugar novo.
- **Ainda falso (sessão do robô):** as garras fecham na borda do tampo do carrinho, uns 17 cm antes do corpo do projetor. Nenhum ponto só de dados dá um toque real (veja "Inspeção de acabamento" e a lista para a sessão do robô).

### 2. Com a bateria em 0%, o robô continua voltando sozinho (não corrigido: sessão do robô)
- Apertei [R] (voltar) com 17% no laboratório. A bateria zerou no caminho e a tela mostrou "BATERIA ESGOTADA", mas o robô seguiu de ré pelo rastro: de 149 m da base para 67 m às 04:01 e 41 m às 04:14 (`cstep_99.png`).
- Com mais alguns minutos ele chegaria à doca vazio. Isso quebra a regra da bateria e vira um atalho: "aperte R e espere".
- Sem o [R] (partida A), o robô morto fica parado, como deve.
- Detalhes para a sessão do robô na lista abaixo.

### 3. Ida e volta com a bateria não fecha para quem dirige como pessoa (decisão do Allan)
- Na partida B, sem desvio, com a antena e quase só com o infravermelho, a ida custou **71%** (100% → 28%). Na partida A, com o desvio pelo túnel sul (~40 m a mais), a bateria acabou antes do laboratório.
- O teste `test_a_careful_round_trip_just_makes_it` mostra que a volta é possível, mas ele dirige a 1,4 m/s em linha reta, sem parar. Ele gasta ~0,25% por metro, com o farol. Eu, corrigindo o rumo a cada curva e quase só com o infravermelho (mais barato), gastei ~0,38% por metro.
- Nada na tela diz que as **células K** são o plano para a volta. A primeira vez que o jogo fala delas é no relatório do fim ("As células K da galeria podem carregar o robô para a volta").
- **Opções:**
  1. a Hellem (ou o objetivo, ao descer a rampa) avisar que a planta marca um banco de baterias no ramal oeste do 1º cruzamento, com o preço (o Eco vem antes);
  2. baixar o gasto na galeria (`drain_scale` 1,6 → 1,3);
  3. deixar como está e aceitar que, sem as células, o robô fica lá embaixo (o desfecho "Gravado" já prevê isso).

### 4. O relatório de "Fora de alcance" ensinava o que o jogador já tinha achado (corrigido)
- Na partida A, achei o entulho (X1) e a galeria oeste (X2), e a bateria acabou no caminho. O relatório disse "Havia outro jeito: A planta da galeria está errada: depois do segundo cruzamento, o caminho vira para oeste" (`bstep_23.png`).
- **Correção:** uma variante "battery" em `report_variants` de `m04/mission.json`, quando o X2 foi achado e a bateria está em zero:
  - `end.fora_de_alcance.decided.battery`: "O robô achou a galeria oeste, mas a bateria acabou antes do laboratório.";
  - `end.fora_de_alcance.other.battery`: "Na galeria a bateria cai rápido: as células K, no ramal oeste do primeiro cruzamento, recarregam o robô, e cada desvio custa caro."
- Teste novo: `test_out_of_battery_in_the_west_gallery_says_so` (e o caso sem bateria vazia continua com a frase da planta).
- **Junto:** "Havia outro jeito: As células..." tinha maiúscula depois dos dois-pontos (também na noite 3). Agora é "Havia outro jeito." seguido da frase, em todas as noites. O EN continua "Another way:".

### 5. O nome do jogador no vídeo passa rápido demais (decisão do Allan)
- O L2 ("Vídeo do laboratório: responsável técnico, Rafa") é a revelação da noite. O aviso dura 3 s e na mesma hora vêm o H1 e a confissão da Hellem em 4 linhas.
- No slide, "Responsável técnico: Rafa" sai pequeno e tremido na câmera do robô, e o minimapa cobre o canto do slide (`shot_c95a.png`, `cstep_96.png`).
- **Sugestão:** o aviso do L2 ficar 6–8 s, ou a confissão esperar o fim do aviso.

### 6. O número do sinal não muda ao longo da galeria (para a sessão do robô e o Allan)
- Depois do primeiro repetidor, o SINAL ficou parado: 39% em toda a partida A e 52% em toda a partida B, por 90 m, até o laboratório.
- É a regra "um repetidor nunca transmite melhor do que recebe": o primeiro repetidor fixa o teto da corrente. Só que o jogador não sabe disso, e o medo do "sinal sumindo" não acontece. O lugar do primeiro repetidor decide o vídeo (precisa de 38%), e nada na tela ensina isso.
- O objetivo diz "Deixe repetidores onde os túneis viram". Seguindo à risca (no 1º canto, logo depois da rampa), a corrente fica boa. Eu deixei o primeiro no 2º cruzamento (52%) e passou raspando.

### 7. Menores (não corrigidos)
- **A antena quase passa despercebida.** A abertura não fala da porta K-49 nem da antena. Só achei as duas porque abri o interfone para outra coisa. Com a antena, o pé da rampa foi de ~82% para 95%. Sugestão (decisão do Allan): a Hellem lembrar, ao começar, que pode abrir a K-49 e descer uma antena.
- **O Teo chama às 03:05, no meio da galeria**, e o objetivo do canto vira "O Teo está chamando em 151,10" até a resposta. Dentro do laboratório, o objetivo próprio ("Olhe o console, o projetor, a fita") ficou escondido por isso (`cstep_62.png` a `cstep_75.png`).
- **Para responder ao Teo**, saí do robô, andei até o rádio e cliquei 14 vezes em ">>" (de 144,10 para 151,10), como na noite 3.
- **O "Disjuntor geral"** da sala de Energia oferece [E] com o disjuntor ligado e não acontece nada (`cstep_80.png`).
- **O robô entre o projetor e a tela** faz sombra nos slides (`cstep_94.png`). É realista; só é preciso dar ré para ler.
- **O X3 (a grade do metrô)** não apareceu em nenhuma das partidas: o ramal leste do 2º cruzamento não leva ao laboratório, e nada me chamou para lá além da fala do Teo.

### Ferramenta (`dev/human_play.gd`, corrigido)
- A telemetria do robô (BAT, SINAL) some no chuvisco quando o sinal está fraco (`zoom_telemetria_ruido_a53.png`). O estado de cada passo agora traz a bateria do robô, o sinal da Linha K e quantos repetidores estão no chão. Para isso, salvei com F5 e reabri o jogo pelo Continuar no meio da partida A.
- **Não foi o jogo:** os primeiros `goto` falharam porque mandei andar através da mesa do rádio; o caminho é pela porta da sala.
- **Erro meu:** abri uma segunda janela do jogo sem fechar a primeira; fechei assim que vi.

## Para a sessão do robô (`tunnel_set.gd`, `robot_body.gd`, `robot_console.gd`)
1. **Bateria 0% com [R]:** o `RobotBody` segue `_follow_trail` com `returning` ligado mesmo com a bateria zerada. O `RobotConsole._refresh` calcula `dead`, mas não cancela a volta (`robot.cancel_return()`). O recuo automático por falta de sinal (`_auto_backtrack`) provavelmente tem o mesmo furo. Não mexi porque o `robot_console.gd` está sendo editado na árvore principal.
2. **"[E]" de coisas fora da câmera:** "[E] pegar a fita-mestra" apareceu com a câmera mostrando uma parede branca. A fita estava a 45° para o lado (`cstep_84.png`). `TunnelSet.target_near` aceita até ~53° fora do eixo (`facing.dot > 0.6`), mais que metade do campo da câmera.
3. **Giro:** um toque curto em A/D gira de 10° a 90°, conforme a latência (0,8 s × (1 − sinal)). Com 52% de sinal, metade dos meus lotes foi para corrigir o rumo. Não trava, mas cansa. Ideias: girar mais devagar com o robô parado, ou mostrar o rumo (N/S/L/O) na telemetria.
4. **Minimapa:** ocupa ~65×100 px numa tela de 1280×720. Com chuvisco, mal se lê (`zoom_minimapa_b2.png`, `zoom_minimapa_c51.png`). Os círculos de alcance dos repetidores (~75 m) são maiores que o mapa e aparecem como arcos soltos por cima do vídeo. Não há marca para o LAB nem para as células. O que funciona: os cruzamentos em T e o tracejado da planta contra a linha cheia do que foi percorrido.
5. **Números da bateria:** na partida B, a ida custou 71% em ~185 m (~0,38%/m com as paradas e o infravermelho; o teste da volta cuidadosa gasta ~0,25%/m com o farol). Veja o problema 3.
6. **Sinal parado em 52%:** veja o problema 6. Talvez mostrar no mapa a qualidade de cada repetidor em número, ou fazer o SINAL da telemetria cair com a distância até o repetidor mais próximo, para dar retorno ao jogador.

7. **Projetor (inspeção de acabamento acima):** a intenção `robot.interact` deveria ir ao `Sim` quando as garras fecham, não no E; a distância de parada do `approach()` (`REACH*0.84`) com o `at.x += 0.12` do `reach()` deixa o braço sem alcançar o próprio alvo, e o `reach()` deveria recusar quando o `solve_error` é grande, em vez de fechar onde parar; a garra de baixo fica ~0,2 m abaixo das outras; a aproximação só termina pelo limite de 6 s quando encosta; um toque real pede um ponto no corpo (o interruptor, por volta de y −1,85, z −127,30), fora de alcance pelo norte: outro `_work("lab_projector")`, ou o projetor mais para a beira norte do carrinho em `line_k_set.gd`. Capturas da inspeção: `dev/out/playtest03/n4/acabamento/` (as de `c_m12.40_m1.94_m127.14_*` são do alvo que ficou).

## O que precisa da decisão do Allan
- Como o jogador fica sabendo das células K para a volta (problema 3): avisar, gastar menos ou deixar.
- Quanto tempo o nome do jogador (L2) fica na tela antes da confissão (problema 5).
- Se a Hellem lembra da porta K-49 e da antena no começo (problema 7).
- Se o sinal deve dar retorno ao longo da corrente (problema 6), junto com a sessão do robô.

## O que funcionou
- **A cadeia de objetivos** leva do começo ao fim sem travar: "Mande o robô para baixo" → "Na galeria o sinal morre rápido" → "O túnel sul da planta está bloqueado. Ache o caminho que a planta não mostra" → "Você está no laboratório" → "Traga o robô de volta antes do Eco".
- **A planta errada** funciona como o CHAPTER_04 pede: o entulho, o "CONFLITO no quadro" e, logo depois, a galeria oeste.
- **A cicatriz** chega pelo interfone no meio da direção do robô, e "Igual à mulher da câmera" arrepia.
- **A antena** faz diferença na hora (95% no pé da rampa), e a Hellem diz o que ela fez.
- **O laboratório:** o console aceso, "Parece o nosso", os slides projetados na parede vistos pela câmera do robô, com a contagem do vídeo, e a confissão com confiança 70.
- **"Contar à Hellem o que você sabe"** sobe a confiança, e a fala de agradecimento é forte.
- **Os dois desfechos** têm texto próprio e dizem o que carrega para a noite 5 (cicatriz, robô perdido, a Hellem ficou).

## Inspeção de acabamento
- O agente `inspetor-acabamento` olhou o "[E] ligar o projetor" com o alvo novo, de vários ângulos e quadro a quadro. **Não aprovou.** O robô agora vai ao carrinho certo, e não à parede vazia, mas:
  1. **o projetor liga antes do toque:** os slides acendem 0,1 s depois do E, e a garra só encosta ~9,6 s depois. A intenção vai ao `Sim` no E, não quando as garras fecham. Isso já acontecia antes da minha mudança;
  2. **com o alvo no centro do projetor** (minha primeira tentativa, `-127.4`), as garras atravessavam o cabo enrolado e o tampo do carrinho. Uma segunda rodada mediu 7 pontos na face norte: nenhum dá toque real. O braço para 8 a 10 cm antes do alvo, a garra de baixo fica 20 cm abaixo das outras e entra no tampo, e chegar mais perto faz o casco empurrar o carrinho. Fiquei com o menos ruim (`-1.94, -127.14`): as garras apoiam na borda do tampo, sem atravessar o projetor nem o cabo;
  3. **o robô empurra o carrinho por até 6 s** na chegada (aproximação que só termina pelo limite de tempo), no alvo do centro; no alvo novo ele assenta em ~2 s;
  4. **chegando pelo oeste, o braço não alcança** o projetor (o carrinho tem 1,27 m de largura);
  5. **na tela do robô, o braço cobre 60 a 70% da imagem** durante o toque;
  6. menor: a lente não acende e a luz do projetor nasce dentro do corpo dele.
- Tudo isso está no código do robô (`robot_console.gd`, `robot_body.gd`, `line_k_set.gd`), e foi para a lista da sessão do robô abaixo.
- O texto novo do relatório ("Havia outro jeito." e a variante da bateria) não foi capturado na tela; o teste confere o texto.

## Commits
- `fa9342a`: o alvo do projetor no carrinho, a variante "bateria" do relatório de "Fora de alcance" (com teste novo), "Havia outro jeito." e o estado do robô no `human_play`.

**Testes:** numa cópia limpa do `origin` (`de22d92`) com as minhas mudanças, `tools/run_tests.sh` deu 440 de 440. Depois de rebasear sobre o `2aa9f8f` (sessão do robô: "a simulação só fica sabendo do trabalho do braço no quadro em que ele acontece"), os testes da noite 4 e do relatório do fim passam. Esse commit pode já ter resolvido o "projetor liga antes do toque"; não conferi na tela.


## Noite 5 de ponta a ponta, sem tela (17/10, revisão R4)

Rodada pelo `dev/dead_time_nights.gd` com outra campanha e outro plano (testes em `tests/scenarios/test_dead_time.gd`):

- **Campanha fraca vencível** (a Hellem cortou a K-49 na noite 4 e foi embora; Teo perdido; nada guardado): cortes às 03:03, gaveta 214 contra a E3, a fita K nova contra a E5 → **Silêncio** (domínio 3).
- **Cortes sem debate** (mesma campanha): **Operador**, relatório "held".
- **Parado a noite inteira**: **Operador**.
- **Campanha mais fraca** (sem a K-49 cortada): o poço continua soldado e nenhum final bom é possível; decisão de design pendente com o Allan.

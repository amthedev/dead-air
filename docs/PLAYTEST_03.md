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
- **Nas configurações**, o interruptor "Mostrar objetivo atual (ajuda)" fica fora da coluna dos outros, porque o rótulo é comprido. Além disso, quem começa pelo "Continuar" (e não pelo "Novo turno") nunca vê a pergunta sobre o objetivo, e ele fica desligado. **Corrigido em 15/10:** o "Continuar" também faz a pergunta, uma vez só, antes de carregar a noite (teste `test_continue_asks_the_objective_question_once`). O interruptor fora da coluna continua aberto.
- **Na planta elétrica**, ao rolar o texto sobra um pontinho da primeira linha no topo.
- **A Hellem da abertura:** ela fica de fato perto da mesa do mapa (posição "home" em (1,9; −4,0)), mas quase fora da vista: só a mão dela aparece no canto, ao lado do tambor vermelho. Outra sessão está mexendo nesse texto.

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
- **Aberto (fora do escopo):** a caixa das notas K8 e K3 tem altura de duas linhas com uma vazia (`Subtitles._place_note`); o halo da névoa volumétrica demora uns 0,4 s a sumir depois que a lâmpada apaga; o tubo da oficina pisca um quadro isolado mesmo fora do Eco; a telemetria do robô é pequena a 1280×720.

## Commits
- `3320691`: `human_play` não pausa quando outra janela toma o foco, segura ações como eventos e informa onde está o robô.
- `4e74705`: objetivos depois da decisão, status da Hellem segurando o B, rótulo da fita fora do EJETAR (sem quadro congelado atrás da transcrição) e teclas do robô no rodapé.

**Testes:** `tools/run_tests.sh` dá 419 de 423. As 4 falhas também aparecem sem as minhas mudanças:
- `test_chapter_two_station_layout` e `test_continue_builds_the_saved_nights_station`, ambos sobre o diário de obras ("works log") na mesa;
- `test_robot_finds_sala_k_and_the_loop_tape` e `test_robot_turns_the_valve`, sobre o robô dirigindo até o alvo.

Elas vêm de edições em andamento de outras sessões em `station.gd` e `robot_body.gd`.

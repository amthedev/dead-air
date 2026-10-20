# R3 — Revisão de design, diversão, narrativa, ritmo e potencial de venda

_17/10/2026. Revisor 3, com olhar de curador da Steam e de jogador exigente de terror psicológico. Não editei nada do projeto além deste arquivo._

**O que li:** `DEAD_AIR.md`, `PROMPT_MESTRE.md`, `docs/HISTORIA.md`, `DIVERSAO.md`, `MISSION_01.md`, `CHAPTER_02..05.md`, `PLAYTEST_01..03.md`, `RELATORIO_15-10.md`, `STEAM.md` e `STATUS.md`; também `data/missions/m01..m05/{mission,events}.json`, `data/nudges/*.json`, `data/hints/m01.json` e os CSVs de `data/i18n/` (m01–m05 e ui).

**O que rodei:** `dev/dead_time.gd` headless, para medir o tempo real de cada noite pelo caminho vencedor. Também olhei as artes da loja (`dev/out/store/header_capsule.png`, `shots_sheet.png`) e conferi os testes de `tests/scenarios/test_m05_dead_air.gd`.

**Duração medida** (`dev/dead_time.gd`, modo `after`, roteiro vencedor, sem tempo de investigação):

| Noite | Tempo real |
|---|---|
| m01 | 9,2 min |
| m02 | 9,1 min |
| m03 | 27,2 min |
| m04 | 7,1 min |
| m05 | 15,4 min |
| **Total** | **~68 min**, para quem já sabe tudo |

Para quem joga pela primeira vez, estimo **2h30 a 4h**. A meta de `DEAD_AIR.md` era de 4 a 6 h.

---

## Respostas curtas

1. **Cumpre a promessa?** Em parte.
   - A noite 1 (a ponte) e a noite 3 (a CAM-04 + linha do tempo) são investigação sistêmica de verdade, e são boas.
   - As noites 2 e 4 são cadeias lineares com checklist.
   - A noite 5 (o clímax) virou "achar o par certo numa lista", e é possível ignorá-la para chegar ao final bom.
   - Terror psicológico: os momentos fortes existem ("Eu não tenho cicatriz", a gaveta 213, o ENSAIO prevendo o console). Mas são poucos e quase todos chegam por texto.
   - "Não parecer FNAF": o jogo não parece FNAF por dentro, **mas a loja e a estrutura de superfície gritam FNAF** (item 3).
2. **Jogabilidade:** a noite 1 tem decisões reais. As noites 2 e 4 são, na prática, "siga os passos", e as dicas da Hellem entregam a resposta em 6 minutos. A espera morta foi quase toda resolvida pelo `ClockPacer`.
3. **Narrativa:** a espinha é boa e tem payoff (cicatriz, gaveta, ENSAIO citando suas escolhas). Mas há **incoerências concretas** de calendário, de datas de fita e de regra do loop, e a revelação da noite 4 é **entregue já na noite 1 e na própria página da Steam**.
4. **Onboarding:** funciona por muleta (objetivo ligado por padrão, lista de passos com [x], dicas por voz). O jogo ainda não foi testado com nenhum jogador de fora.
5. **Pronto para vender:** ainda não.
   - A noite 5, o final do jogo, **nunca foi jogada pela tela**.
   - O único teste humano foi o do Allan, nas noites 1 e 2: ele teve o pior final na noite 1 e saiu para o menu no meio da noite 2.
   - A divulgação de IA na página está desatualizada.

---

## Problemas, do mais grave ao menos grave

### 1. A noite 5 (o clímax e os 4 finais) nunca foi jogada pela interface, e só um humano jogou alguma coisa
- **Evidência:**
  - `RELATORIO_15-10.md` §3: "5 | não jogada (Allan pediu para parar)". §5: "Noite 5 não foi jogada pela tela".
  - `STATUS.md`, próxima tarefa 1: "O Allan jogar a campanha inteira em ordem".
  - `PLAYTEST_02.md`: o único humano (Allan) jogou as noites 1 e 2. Na 1, convenceu a Hellem a ir pela pista usando o sensor que diz que a pista está comprometida e teve o desfecho **Ferida**. Na 2, **saiu para o menu** sem fechar a noite.
  - Todos os outros "playtests" são o Claude jogando com o código à vista. `PLAYTEST_03` §1: achou o duto "**lendo a posição do robô num save rápido**, o que um jogador não pode fazer".
- **Por que é o mais grave:** um jogo de dedução só se valida com gente que não conhece a resposta. Hoje não existe nenhuma medida de "isso é divertido?" (a pergunta de `DEAD_AIR.md` §7) vinda de alguém de fora.
- **Correção:**
  1. Antes de qualquer outra coisa, o Allan joga a campanha de 1 a 5.
  2. Depois, 5 a 8 pessoas de fora jogam a build de Windows (amigos ou um Discord de terror indie). Cada uma recebe o `PlaytestLog` ligado e três perguntas: onde travou, o que achou chato, o que entendeu da história.
  3. Nada de página pública antes disso.

### 2. O final "Silêncio" ignora o debate e quase não depende da campanha; a promessa "cada noite pesa na seguinte" é fraca na prática
- **Evidência:**
  - `data/missions/m05/mission.json` → `outcome_rules`: `silencio_real` exige só `k.cut.station` + `k.cut.riser` + `k.cut.lab`. Não pede domínio do ENSAIO nem prova de noite anterior nenhuma.
  - `test_m05_dead_air.gd::test_tonight_alone_can_silence_it`: **só com as provas da própria noite** (F1, F2, F3, F5, F6) o domínio vai a **0**. Isso contradiz `CHAPTER_05.md` §2.1 ("O 0 exige a campanha").
  - "No Ar" pede domínio ≤ 2, alcançável sem nada guardado.
  - Só o final oculto lê o que veio das noites 1–4 (`acts.send_d1.requires`).
  - Os piores desfechos da noite 1 não deixam marca: em Ferida e Silêncio a Hellem aparece na noite 2 mesmo assim, só com −10 de confiança (`m02 carry.trust_offsets`).
- **Efeito:**
  - O mecanismo mais original do clímax (derrubar o ENSAIO com provas checando a origem) é opcional para o final "bom".
  - A frase da loja "No fim, o que você guardou é o que você pode usar" (`STEAM.md` §5) vale só para o final oculto.
- **Correção (implementável em dados):**
  - Silêncio exige `ensaio.hold <= 3`. Sem isso, cada corte é desfeito pelo ENSAIO ("Eu sempre volto"), usando o `trip_breaker` que já existe.
  - As provas F (desta noite) derrubam **no máximo 2** afirmações. As outras exigem as C (campanha). Basta tirar F2/F6 de `debate.claims.E2/E3` e deixar F3 só para E5.
  - Na noite 2, depois de Ferida, a Hellem passa a primeira hora deitada e sem tarefas. Depois de Silêncio, ela chega às 02:30, e não no começo.

### 3. A loja vende FNAF e entrega a reviravolta da noite 4 na primeira frase
- **Evidência:**
  - `header_capsule.png`: cadeira vazia de frente para um console com monitores, luz de pendente e **uma silhueta parada na porta**. É a iconografia exata de "segurança noturno vigiando câmeras, com algo vindo pela porta".
  - `shots_sheet.png`: 2 das 7 telas são bancos de CCTV, e uma é a cadeira no escuro, com lanterna.
  - Por baixo, a estrutura também é FNAF: "Noite N" + relógio até as 04:12 + orçamento de energia em unidades que obriga a desligar câmeras + apagão ao estourar.
  - Descrição curta: "E a voz que responde no rádio é a sua". `HISTORIA.md` §4 diz que a **noite 4** revela que a voz é do jogador ("decisão do Allan, 13/10").
  - Descrição longa: "sem sustos baratos", mas a arte promete uma presença na porta que o jogo nunca entrega. Quem compra pelo susto vai reclamar que "nada acontece".
- **Correção:**
  - Refazer a key art com o que só o DEAD AIR tem: o Quadro de Sinais com fios e o cartão CONFLITO, a parede da linha do tempo, ou a CAM-04 com o bonde inteiro e em chamas em tela dividida. Tirar a silhueta.
  - Primeira screenshot: o quadro com "1 fonte independente" e os metadados. Segunda: a montagem da Rua Aurora.
  - Descrição curta sem o spoiler, por exemplo: "...E uma fita gravada amanhã já sabe o que você vai dizer."
  - Na página e no menu, chamar de "Dia 3 … Dia 7" ou "Turno", e não de "Noite N" (veja o item 6).

### 4. As noites 2 e 4 são "siga as instruções", e as dicas da Hellem dão a resposta pronta
- **Evidência, noite 2:** cadeia linear K1 → K0 → K2 → K3 → K8 → K4 → K5 → K6 → K7 → decidir, com um só caminho em cada passo.
  - O objetivo lista os passos e marca `[x]` (`obj.m02.step.*`: "o registrador", "as plantas antigas", "a Hellem, na alavanca"...).
  - No PLAYTEST 03, a investigação inteira levou "~18 min do relógio do jogo (01:28 → 01:46)".
  - A decisão final (cortar, isolar ou ignorar) não muda nada na própria noite, só cartela e flags.
- **Evidência, dicas** (`data/nudges/*.json`): duas falas em cada passo, aos 3 e 6 min sem progresso (2,5 e 5 na noite 1). A segunda é a solução literal:
  - `m02.mara.nudge_k_tunnel_2`: "Uns doze metros da base do robô, um duto velho à esquerda. Para ali e vira a câmera."
  - Pior: `m02.mara.k_duct` fala isso **sempre**, assim que o K5 é achado (`events.json k_duct_hint`), sem o jogador ter travado.
  - `m03.mara.nudge_montage_2`: "A porta forçada, o clarão, o fogo, o que sobra depois. Nessa ordem. E nada disso é desta noite, então vai na corda de baixo." Isso é a resposta inteira da mecânica central da noite 3.
  - `m05.mara.nudge_e1_2` … `e5_2`: dizem qual prova usar em cada afirmação. `nudge_e5_2` chega a dizer "Abre a S-49 no painel de energia primeiro".
  - Não existe ajuste para desligar as dicas: `settings.gd` só tem `game/objective`.
- **Efeito:** um jogador médio passa 6 minutos sem achar o próximo papel e o jogo resolve por ele. É o oposto do Obra Dinn, que o próprio `DIVERSAO.md` cita.
- **Correção:**
  1. Opção "Dicas da Hellem: desligadas / sutis / completas" nos ajustes, com padrão "sutis" (só a 1ª fala de cada passo).
  2. A 2ª fala só depois de 10 min, e reescrita para apontar o **lugar**, não a **resposta**. Por exemplo, na montagem: "Nada pega fogo antes da faísca. E nada disso é desta noite."
  3. Tirar o `k_duct_hint` automático: o cabo K na parede do túnel (já feito) é a pista.
  4. Objetivo com passos `[x]` só no modo "completas".
  5. Na noite 2, dar uma segunda via real até a Sala K: a Hellem com o maçarico na K-49 (que já existe na noite 4) **ou** o robô, e cada uma custa algo diferente (tempo do maçarico × bateria). Assim a decisão vira escolha.

### 5. A reviravolta da noite 4 ("a voz é sua") é telegrafada desde a noite 1
- **Evidência:**
  - Noite 1, fita S12, metadado `meta.voice_match_operator` (`m01/signals.json:57`): "Impressão de voz: … um arquivo não abre ('OPERADOR RK-7', bloqueado pela ordem 49/K)". O jogador **é** o operador da RK-7, e a pista fica óbvia na primeira hora.
  - O menu principal já mostra "TURNO 214" e "{operator}? / VOCÊ AINDA ESTÁ AÍ" (`menu.crt.1..3`).
  - A loja diz "a voz… é a sua" (item 3).
  - `HISTORIA.md` §4 registra que esse foi justamente o defeito corrigido em 13/10 ("a revelação da noite 4 chegava sem surpresa"). A correção ficou incompleta.
- **Correção:**
  - Na noite 1, o metadado diz só "voz masculina, sem correspondência no registro aberto".
  - O nome "OPERADOR RK-7" aparece só na noite 2 (como já está em `m02/signals.json:192`), com o arquivo bloqueado.
  - Trocar `menu.crt.1` por algo neutro ("REGISTRO ABERTO") até o jogador concluir a noite 3.

### 6. Incoerências de calendário e de datas (num jogo cujo tema é "confira o carimbo")
- **Contagem de noites em quatro sistemas diferentes:**
  - menu "Noite 3 — A Cidade Impossível" (`menu.night`), cartela "CAPÍTULO 3 · Dia 5" (`chapter.day`);
  - `HISTORIA.md` "sete noites", a loja "cinco noites";
  - o ENSAIO diz "**Na primeira noite** ela atravessou" (`m05.ensaio.m01_*`, que é o Dia 3) e logo depois "**Na quarta** você puxou o meu fusível" (`m02_*`, Dia 4), "Na quinta", "na sexta".
  - Para o jogador, a "primeira noite" vem imediatamente antes da "quarta".
  - **Correção:** o ENSAIO fala "Na terceira noite…" no m01 e o menu passa a "Dia 5 — A Cidade Impossível".
- **Sétimo Eco fora de conta:** o Silêncio é em D1 23:47, e o Eco das 04:12 começa "desde D2" (`MISSION_01.md` §2). Os Ecos de D2…D7 são **seis**, não sete; o "CICLO 4/7" do rack na noite 2 (D4) seria o 3º.
  - **Correção:** o primeiro Eco é D1 04:12 com o ensaio já rodando antes do Silêncio (uma linha num documento do lab); ou a etiqueta passa a contar dias: "DIA 4/7".
- **A fita S12 tem a data errada para o próprio final:** `tapes.tx_meta` "Gravado **D4 03:40**". O final No Ar (`end.no_ar.coda`) diz que esse aviso "era você, **desta noite**" (D7, ~04:12). E em D4 03:40 o jogador está jogando a noite 2 e nunca grava nada.
  - **Correção:** carimbo "Gravado D7 04:12 · recebido D2 04:12". Fica coerente e mais arrepiante.
- **A gaveta:** `sig.G214.note` diz "A de cima, a mais nova, é de ontem", mas o texto dela é "Turno 213. Dia 3". **Correção:** "A de cima está datada Dia 3, como todas."

### 7. A regra do loop não fecha: "fecha de vez no sétimo Eco" × "213 voltas"
- **Evidência:**
  - `m05.intro`: "Às 04:12 o ensaio se fecha de vez"; `HISTORIA.md` §2: "No sétimo, ele fecha de vez… para sempre".
  - Mas o mesmo jogo diz que isso já aconteceu 213 vezes e que o operador volta ao Dia 3 sem memória (`HISTORIA.md` §3.6, `end.operador.body`).
  - Então qual é a ameaça? E como um **homem de carne** volta no tempo por causa de um sistema que **grava e reproduz** sinais? Nada no jogo explica a amnésia ou o retorno físico.
  - Quem joga mistério (Outer Wilds, citado em `DIVERSAO.md`) cobra uma regra consistente.
- **Correção:**
  - Um slide a mais no vídeo do laboratório (`lab.slide_4`) com a regra, por exemplo: "Protocolo de ciclo: no 7º ressincronismo, o ensaio restaura o estado de D3, incluindo a memória da equipe ligada à rede". Assim o operador é parte do que é ensaiado.
  - Trocar "se fecha de vez" por "se fecha de novo — e desta vez você sabe".
  - A ameaça passa a ser "esquecer outra vez", o que casa com o final Operador.
- **Coda do final oculto:** "Não há ninguém na RK-7. Nunca houve" contradiz a RK-7 ser uma estação real com 1971 na planta. E um chamado "alguém? qualquer estação…" numa cidade que **nunca calou** sugere outra catástrofe sem explicar.
  - Ou isso é um gancho deliberado, e então precisa de uma linha que o ancore ("a RK-7 foi desativada em 2048"), ou deve ser cortado.

### 8. A "outra Hellem" (o melhor mistério do jogo) não tem payoff
- **Evidência:** ela aparece três vezes:
  - na fita da CAM-02 ("94% de correspondência na passada", noite 1);
  - na CAM-03, que mostra a chegada dela no futuro;
  - no R5 com a cicatriz, na noite 3.
- No m05 não há nenhuma linha sobre ela. O único fechamento é `m05.ensaio.m01_rota_longa` ("Era ela"), que só aparece no caminho da rota longa.
- A cicatriz só se realiza se o jogador pedir o maçarico na K-49 (opcional na noite 4 quando K não foi cortada).
- **Correção:** na noite 5, a CAM-01 ou a CAM-02 mostra a outra Hellem com cicatriz parada olhando para a câmera às 03:25, junto da chamada falsa (`m05.fake.call`), e o ENSAIO diz: "Aquela é a de 212. Ela também ficou." Isso dá peso à falsa Hellem, que hoje "não muda nada" (`CHAPTER_05.md` §2.6).

### 9. O clímax é por horário e por lista, não por raciocínio
- **Evidência:** as afirmações E1…E5 chegam por relógio (02:50, 03:05, 03:20, 03:35, 03:50 em `m05/events.json`), uma a cada 15 min de jogo (~7 min reais). O jogador responde escolhendo um cartão numa lista.
- A prova contaminada (TX/V1 queimam) é a única ideia que exige pensar, e a dica `nudge_e5_2` a entrega.
- Para o Silêncio, o robô refaz a galeria da noite 4 (`CHAPTER_05.md` §2.2: "a galeria é a do cap. 4, agora conhecida"). É repetição, contra a regra "Evitar repetição" de `DEAD_AIR.md`.
- **Correção:**
  - O ENSAIO lança a afirmação seguinte **assim que a anterior é derrubada** (ou no horário, o que vier primeiro). Assim o ritmo é do jogador.
  - Cada resposta exige **dois** cartões que se completam: a prova + a origem limpa. Por exemplo, E4 = a montagem (C6) + o Teo ao vivo (F1). Isso reaproveita a regra das "fontes independentes" da noite 1.
  - Para o corte do laboratório, um caminho novo (a Hellem pelo poço já existe), ou o robô com a galeria agora alagada por um rompimento que o ENSAIO causa.

### 10. Recomeçar a semana para o final oculto custa 3–4 horas
- **Evidência:**
  - O final oculto exige as cinco peças das noites 1–4 (`acts.send_d1`).
  - "Repetir esta noite" e "Repetir a partir da decisão" só valem para a noite que acabou (`ending_card.gd`), e não há seleção de capítulo (`main_menu.gd:3`, decisão do Allan).
  - Quem perde o gravador na noite 1 (confiança < 60) só descobre na noite 5, e precisa "Começar a semana de novo".
  - A conquista `ALL_ENDINGS` obriga a isso.
- **Correção:**
  - Depois do 1º final, liberar "Rever um dia" no menu, que carrega o save de decisão daquele dia e refaz em cascata as flags das noites seguintes.
  - Ou, no fim da noite 5, mostrar quais das 5 peças faltaram ("Faltou: o gravador da Hellem, Dia 3").

### 11. Duração e conteúdo abaixo da promessa, e a revelação central chega pelo papel
- **Evidência:**
  - ~68 min reais pelo caminho mínimo e 2h30–4h numa primeira jogada, contra 4–6 h de meta.
  - Três das cinco reviravoltas chegam por texto (gaveta, slide "Responsável técnico: {operator}", afirmações do ENSAIO).
  - O operador nunca vê a cidade fora de câmera: o jogador só "sai" no texto do final Silêncio.
- **Correção:**
  - Não esticar. Vender como "thriller de 3 horas" e tirar o "4–6 h" de qualquer texto público.
  - Investir em **uma** cena encenada por noite. Exemplos:
    - na noite 4, o projetor do lab tocando com a voz gravada do jogador;
    - na noite 5, a CAM-03 mostrando o jogador de costas (já previsto) **um segundo antes** do movimento dele.

### 12. Voz: só PT-BR, origem não documentada, e a "voz do jogador" é sempre masculina
- **Evidência:**
  - `assets/audio/voice/pt_BR/` tem 260 `.ogg` (24 kHz mono, `libsndfile`), **fora do git** (`?? assets/audio/`), sem registro de quem gravou. O nome `dev/out/trailer/DEAD_AIR_Hellem_Virgilia_*.mp4` sugere uma voz nomeada.
  - `STEAM.md` §5 diz: "Vozes: não há dublagem; o rádio usa síntese procedural, sem IA".
  - Não existe `voice/en/`, então o inglês (o maior mercado da Steam) tem só chiado.
  - A história presume um operador homem ("voz de homem… quase familiar", `end.transmission`; "voz: não identificada (masculina)", `tapes.k_loop_meta`), mas o jogador escolhe qualquer nome.
- **Correção:**
  - Documentar a origem das vozes. Se houver TTS ou IA, **atualizar a divulgação de IA** antes de enviar à Valve: a declaração falsa é motivo de remoção.
  - Dar ao inglês as vozes ou o mesmo tratamento; a página não deve anunciar dublagem em EN.
  - Pôr "voz do operador: grave / aguda" ao lado do nome no início, com as falas do ENSAIO e da fita K em duas versões. Ou deixar a voz do operador sempre tão picotada que o gênero não se perceba.

### 13. Andar até a sala de energia na hora apertada, e o robô longe do rádio
- **Evidência:** `PLAYTEST_03`, "Recomendado": toda noite começa com 0–2 U livres, e só o painel desliga cargas. O elevador da noite 1, a SE-07 da noite 3 e o amplificador da noite 5 obrigam a ir e voltar. Além disso, o robô não tem interfone (cerca de 35 m até o rádio). `RELATORIO_15-10.md` §6.1 deixa isso para decisão do Allan.
- **Correção:**
  - Os comandos de campo podem **desligar** qualquer carga; rearmar continua no painel, que é onde está a tensão.
  - Pôr um botão de interfone no console do robô.

### 14. Menores
- **`m03.teo.where` e o relógio do Teo:** "Antes das três e vinte não" junto com "saímos às 03:30" faz o jogador esperar de 02:31 a 03:30 numa noite já decidida. O `ClockPacer` resolve (58 s de espera morta medidos), mas convém conferir com um humano.
- **Repetição de texto:** "Andei três noites até você" aparece igual em `m04.mara.confess` e `m05.mara.confess`. Quem ouviu na noite 4 ouve de novo na 5 (`hellem_confess` exige `not carry.confessed`; conferir se o carry está ligado).
- **`end.prototype*`** ("Fim da primeira noite…"): a chave diz "protótipo", o texto está bom; renomear para não parecer provisório nos logs.
- **`book.board.body`** "Regra da casa: uma informação vale o que vale a fonte dela" e a anotação de turno "Não acredite em nada só porque duas telas concordam" dão a lição da noite 1 por escrito antes de ela ser vivida. Sugiro manter só a das anotações (que é diegética e vira payoff no turno 215).
- **"Você não sai da sala"** (descrição curta) contradiz a estação explorável, que é argumento anti-FNAF.

---

## O que está forte (não mexer)
- **Noite 1 inteira:**
  - "dois contra um" → abrir metadados → "o boletim só repete a câmera";
  - três rotas boas e uma armadilha convincente;
  - a Hellem com vontade própria e prazo.
  - É o melhor tutorial-dedução que vi num indie desse porte.
- **Noite 3:** a CAM-04 queimando e desqueimando, CONFERIR com "N peças fora do lugar", o Teo que não aceita "confie em mim" e "Eu não tenho cicatriz".
- **O ENSAIO** comentando o console antes de você sentar (`m05.ensaio.focus_*`) e as derrotas dele (`lose_E3`: "Duzentos e treze turnos, e eu nunca protegi ninguém. Só guardei você.").
- **Relatórios de fim** que mostram o caminho não escolhido e a hora do erro (SE-07).
- **`ClockPacer`:** espera morta medida hoje em 19–84 s por noite, contra 23–74 min antes.

## Pronto para vender: lista do que falta na página e no produto
1. Testes com jogadores de fora (item 1) e a noite 5 jogada pela tela.
2. Key art e descrição novas, sem spoiler e sem a iconografia do FNAF (item 3).
3. Divulgação de IA correta sobre as vozes (item 12). Os modelos do Meshy já estão declarados; esperar resistência de parte do público, e por isso as screenshots precisam ser as melhores do jogo.
4. Requisitos medidos num PC real (`STEAM.md` diz "estimativa"). O build de macOS está prometido em `DEAD_AIR.md`, mas não há depot.
5. A trava "PT: com vozes / EN: sem vozes" indicada na tabela de idiomas da Steam.
6. Uma demo (Dia 3) para o Next Fest: é o argumento de venda mais forte e não tem spoiler.

**Reclamações prováveis nas reviews, se lançar hoje:**
- "A capa promete susto e não acontece nada."
- "A personagem me diz a resposta."
- "Curto."
- "Tive que recomeçar tudo para o final secreto."
- "Usa IA."
- "Sem voz em inglês."
- "O final bom não usa nada do que eu fiz."

**Preço sugerido:**
- O plano atual (`STEAM.md`) é gratuito. Para um primeiro jogo com assets de IA, sem público e com ~3 h, o gratuito é defensável se o objetivo for portfólio e wishlist para um próximo jogo (a HISTORIA já planta a RK-3).
- Se o objetivo for receita: depois das correções 1–6, **US$ 7,99** (R$ 21,99 no preço regional), com 20% de desconto no lançamento e a demo gratuita.
- **Não** cobrar US$ 12+ com a duração e a produção atuais.

---

## PRONTO PARA LOJA: NÃO

**Por quê:**
- O final do jogo nunca foi jogado por ninguém pela tela.
- Nenhum jogador de fora testou nada.
- A página da Steam entrega a reviravolta principal e vende um jogo de câmeras com uma figura na porta, que é exatamente o que o design jurou não ser.
- O clímax e o final "Silêncio" não dependem do que o jogador fez nas noites anteriores, o que derruba a principal promessa ("cada noite pesa na seguinte").
- A divulgação de IA sobre vozes está desatualizada.

O núcleo (noites 1 e 3, o Quadro de Sinais, o ENSAIO) é bom e diferente. Com os itens 1 a 6 resolvidos e uma rodada de playtest externo, vira um lançamento honesto de ~3 horas.

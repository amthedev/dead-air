# R3b — 2ª rodada: design, diversão e prontidão comercial

_17/10/2026. Revisor de design e comercial, olhando como um publisher que decide se o jogo vende na Steam. Não editei nada do projeto além deste arquivo e não abri janelas do Godot._

**O que li:** `CLAUDE.md`, `DEAD_AIR.md`, `PROMPT_MESTRE.md`, `docs/HISTORIA.md`, `CHAPTER_02..05.md`, `DIVERSAO.md`, `STEAM.md`, `VOZES_ORIGEM.md`, `PLAYTEST_01..03.md`, `STATUS.md`, `revisao/R3_design.md`. Também `data/missions/m02` e `m05`, `data/nudges/*`, `data/anomalies.json` e os CSVs de `data/i18n/` (com o `git diff` de tudo o que mudou desde a R3, ainda **sem commit**). Olhei os scripts tocados: `nudges.gd`, `settings.gd`, `objective_hint.gd`, `bridge_east.gd`, `line_k_set.gd`, `ending_card.gd`, `main_menu.gd`, `panel_fire.gd` e `player_mind.gd`.

**O que rodei:** `dev/dead_time.gd` headless, no modo `after` (pelo roteiro vencedor de cada noite). Também contei os arquivos de voz contra as chaves de fala.

| Noite | Tempo real (R3) | Tempo real (agora) |
|---|---|---|
| m01 | 9,2 min | 9,2 min |
| m02 | 9,1 min | 9,1 min |
| m03 | 27,2 min | 27,2 min |
| m04 | 7,1 min | 7,1 min |
| m05 | 15,4 min | **37,6 min** (o Silêncio agora pede o debate) |
| **Total** | ~68 min | **~90 min**, para quem já sabe tudo |

**Duração honesta para a loja:** 3 a 4 horas na primeira semana; mais 1 a 2 horas para ver os quatro finais.

---

## 1. As mudanças desde a R3: resolveram? criaram outro problema?

| Mudança | Resolve? | Problema novo |
|---|---|---|
| **Silêncio exige domínio ≤ 3** (`m05/mission.json` `outcome_rules`, `settled_when`, `idle_when`; `events.json all_cut_held`; fala `m05.ensaio.holds`; relatório `end.operador.decided.held`) | **Sim, no principal.** O debate deixou de ser opcional, e o "Eu não estou nos fios" é uma ótima virada. | (a) **O domínio não aparece em lugar nenhum durante a noite**: só no cartão do fim (`ending_card.gd:197`). O final principal depende agora de um número que o jogador não vê (veja MÉDIO 6). (b) A barra é baixa: `hold_start` 5, ou seja, **duas vitórias bastam**, e com cartões desta noite (E1←F1/F5, E3←F2). Aceito a justificativa de não negar provas verdadeiras, mas aí a loja não pode prometer que a campanha decide o fim (veja GRAVE 1). |
| **Afirmações no ritmo do jogador** (`early` em `claim_E2..E5`; teste `test_the_next_claim_comes_once_the_last_is_answered`) | **Sim.** O clímax deixou de ser "esperar o relógio". | Nenhum visto nos dados. Falta conferir na tela se a fala `lose_E1` e a `claim_E2`, 1 s depois, não se atropelam nas legendas. |
| **Slide "Protocolo de ciclo"** (`lab.slide_3`, 5 slides × 24 s em `line_k_set.gd:550`) e **intro "se fecha de novo, e desta vez você sabe"** (`m05.intro`) | **Em parte.** A regra do loop agora existe e explica a amnésia. | O slide **só é visto se a noite 4 der certo** (robô no laboratório, projetor ligado, olhando a câmera do robô por 24 s). Quem teve "Fora de alcance" chega à noite 5 com um "desta vez você sabe" que não sabe nada. Basta o ENSAIO repetir a regra numa fala da noite 5. |
| **Coda do final oculto** (`end.antes.coda`) | **Sim.** "Uma moça testando um rádio velho" é um fechamento bonito, sem anunciar outra catástrofe. | Menor: o corpo diz "a RK-7 nunca **precisou** de operador" e a coda diz "nunca **teve**". Uma estação de 1971 teve operadores. Fique com "precisou" nas duas. |
| **A outra Hellem na CAM-01 às 03:25** (`fake_call` → `double.cam01`, `the_other_one` às 03:26, some às 03:28; `bridge_east.gd:140`) | **Sim, em ideia.** Dá o payoff que faltava, e "a da volta duzentos e doze" é forte. | Ela fica **só 2 minutos de jogo (~1 min real)**, e só se a CAM-01 estiver ligada e o jogador olhando. Na noite 5 o jogador está no rádio (debate) ou no robô. A maioria vai **ouvir** a fala e não ver nada. Correção: ela fica até a CAM-01 ser vista uma vez, ou até o Eco, e o banco de câmeras dá o mesmo alerta da CAM-03. |
| **Noite 2 reformulada** (`m02.mara.found_door`, `at_lever`, `holding`, `let_go`; `CHAPTER_02.md`; `k_duct_hint` removido) | **Sim, boa melhora.** A Hellem relata sem concluir, o jogador vai olhar com os próprios olhos, e o "agora!" no pulso de K vira um teste de tempo de verdade. | A cadeia continua com **um caminho só** até a Sala K, e a decisão (cortar, isolar, ignorar) não muda nada na própria noite (veja MÉDIO 4). |
| **Dicas sutis por padrão** (`game/hints` = 1; `nudges.gd` só dá a 1ª fala; checklist `[x]` só em "Completas") | **Sim.** As primeiras falas de `data/nudges/*.json` apontam o lugar, não a resposta. | **Foi além do pedido.** Todos os textos de objetivo (`obj.*` em `ui.csv`) viraram frases poéticas e **perderam informação operacional que veio de playtest**, também no modo "Completas". Veja GRAVE 2. |
| **Divulgação de IA** (`STEAM.md` §5) | **Sim.** Agora é honesta e completa: Meshy, Stable Audio Open, Chatterbox, a atriz e a voz clonada do Allan com autorização. | Coisas do Allan: um termo de cessão por escrito da atriz para uso comercial; conferir a licença do Stable Audio Open (comunitária da Stability, grátis para uso comercial abaixo de US$ 1 milhão por ano). |
| **`docs/VOZES_ORIGEM.md`** | **Sim**, cumpre o registro. | `assets/audio/` (524 arquivos, incluindo as 52 tomadas da atriz) **não está no git** (`?? assets/audio/`). Um disco perdido leva as vozes junto. E 24 falas não têm arquivo (veja GRAVE 3). |

---

## 2. Itens abertos da R3, reavaliados

| Item da R3 | Ainda é problema? | Peso nas vendas e avaliações | Correção mínima que dá mais resultado |
|---|---|---|---|
| **Texto e arte da loja** | **Sim, nada mudou.** A descrição curta ainda diz "a voz que responde no rádio é a sua" (o spoiler da noite 4), "Você não sai da sala" (falso: a estação é explorável) e "Cada noite pesa na seguinte. No fim, o que você guardou é o que você pode usar" (vale só para o final oculto). As tags ainda trazem "Free to Play" e "Simulation". A arte de `dev/out/store/` é de 13/10, ainda com a silhueta na porta. Não há screenshot do Quadro de Sinais nem da parede da linha do tempo. | **Alto.** A página é o único vendedor de um estúdio sem público. Silhueta na porta e câmeras atraem o público do FNAF, que vai reclamar que "nada acontece". | Reescrever `STEAM.md` §5 (proposta na seção 3) e refazer a capa e as duas primeiras screenshots com o quadro e a CAM-04. |
| **Telegrafar a virada da noite 4** | **Quase resolvido no jogo.** `meta.voice_match_operator` está neutro e `menu.crt.1` virou "147,30 / REGISTRO ABERTO". Sobra **a loja** (acima). | Alto enquanto a loja disser isso; baixo no jogo. | Só o texto da loja. |
| **Noites 2 e 4 "siga instruções"** | **Menos.** A noite 2 ganhou o teste de tempo e a Hellem que só relata, e o checklist sumiu. A noite 4 é direção, bateria e repetidores (habilidade). Mas na noite 2 o caminho continua único e a escolha final não pesa na noite. | Médio. É a noite logo depois da melhor (a 1), e cai dentro das 2 horas de reembolso da Steam. | Uma segunda via real até a Sala K (a Hellem com o maçarico na K-49 **ou** o robô, cada uma com seu custo). Se não der, que a decisão mude algo antes das 04:12: isolar deixa a CAM-03 apagada no resto da noite, e cortar faz o ENSAIO falar uma vez no alto-falante. |
| **Duração** | O caminho mínimo é ~90 min; a primeira vez leva 3 a 4 h. `DEAD_AIR.md` ainda diz "4–6 horas". | Médio. "Curto" pesa pouco **se o preço e o texto forem honestos**. | Escrever "3 a 4 horas" na loja; nunca "4–6 h". |
| **Recomeçar a semana para o final oculto** | **Sim, nada mudou.** Não há "Rever um dia" nem a lista do que faltou. | Médio. Gera reviews de "tive que jogar tudo de novo", e a conquista `ALL_ENDINGS` obriga a isso. | No cartão do fim da noite 5, listar quais das 5 peças de `acts.send_d1.requires` faltaram e em que dia. Os dados já existem; é texto, não sistema. |
| **Voz do operador sempre masculina** | **Sim.** O ENSAIO, a fita K e as transmissões usam a voz clonada do Allan. O texto diz "voz masculina" (`meta.voice_match_operator`, `tapes.k_loop_meta`), "voz de homem" (`sig.K7.*`, `end.transmission`). | Médio. A virada "soa como você" falha para quem escolhe um nome feminino: metade da surpresa da noite 4/5. | Barato: trocar os textos por "voz não identificada" e pôr no ENSAIO um filtro mais picotado, que esconda o timbre. Caro: uma segunda voz (pede uma doadora com autorização). |
| **Inglês sem vozes** | **Sim.** `voice_lines.gd` procura `voice/<idioma>/`. Em inglês **todas** as falas viram o "babble" sintético. | **Alto no maior mercado da Steam.** A Hellem dublada é o melhor ativo do jogo, e o jogador de língua inglesa nunca a ouve. | Opção "Vozes: português (com legendas) / nenhuma", com padrão português também em EN. A cidade é brasileira, e voz original com legenda é normal no gênero. Na tabela de idiomas da Steam: EN = interface + legendas, sem áudio. |
| **Repetição** | Em parte. A confissão duplicada foi protegida por `carry.confessed`. O robô ainda refaz a galeria da noite 4 para o corte do lab no Silêncio. Entraram tarefas novas de ir e vir: lanterna com bateria e carregador, fogo no painel, extintor. | Médio-baixo. | Abrir a galeria com uma mudança real na noite 5 (trecho alagado ou o ENSAIO movendo a corrente de repetidores). |
| **Andar até a sala de energia** | **Sim, nada mudou** nos comandos de campo. O rádio portátil [V] ajuda a pedir coisas à Hellem de qualquer lugar. | Baixo-médio. | Os comandos de campo podem **desligar** cargas; religar continua no painel. |
| **Robô sem interfone** | **Sim.** O [V] só funciona fora dos consoles (`hellem_talk.gd:78`: `player.console == null`). | Baixo. | Aceitar o [V] também dentro do console do robô. |

---

## 3. Página da Steam: proposta

_Preço, texto final e data são decisão do Allan. Abaixo vai a minha recomendação, pronta para ele aprovar ou mudar._

### Descrição curta (até 300 caracteres; contei: PT 249, EN 246)

**PT:** Quatro da manhã na RK-7, a última estação de retransmissão de uma cidade que se calou. Cruze rádio, câmeras, sensores e fitas para descobrir qual sinal mente e guiar quem ainda está lá fora até o próximo Eco. Só que uma das fitas foi gravada amanhã.

**EN:** Four in the morning at RK-7, the last relay station of a city gone silent. Cross-check radio, cameras, sensors and tapes to find which signal is lying, and guide the people still out there to the next Echo. One of the tapes was recorded tomorrow.

### Descrição longa (PT)

DEAD AIR é um suspense de investigação em primeira pessoa, sem combate e sem sustos de pular da cadeira. Durante cinco noites, do terceiro ao sétimo dia, você opera a RK-7: o rádio, a energia, as câmeras de rua, as fitas antigas e um robô de manutenção que desce aonde ninguém aguenta respirar.

- **Todo sinal tem uma origem.** Duas telas que concordam podem estar repetindo a mesma mentira. O Quadro de Sinais mostra quem viu, quem copiou e o que não bate.
- **A energia é curta.** Ligar uma câmera pode apagar outra; o que você deixa no escuro também conta.
- **Gente de verdade do outro lado.** A Hellem atravessa a cidade com um rádio e decide se confia em você. O grupo do Teo está preso no hospital.
- **Uma regra nova por noite:** uma ponte que pode cair, uma energia que não está na planta, uma câmera que mostra duas versões da mesma rua, um túnel que a planta esconde e, por fim, uma voz que discute com você.
- **Quatro finais, um deles escondido.** O que você descobre ao longo da semana muda o que você consegue fazer no fim.

Cerca de 3 a 4 horas para a primeira semana. Vozes em português do Brasil; em inglês, textos e legendas.

### Long description (EN)

DEAD AIR is a first-person investigation thriller with no combat and no jump scares. For five nights, from the third day to the seventh, you run RK-7: the radio, the power, the street cameras, the old tapes, and a maintenance robot that goes where no one can breathe.

- **Every signal comes from somewhere.** Two screens that agree may be repeating the same lie. The Signal Board shows who saw it, who copied it, and what doesn't add up.
- **Power is short.** Turning one camera on may turn another off; what you leave in the dark counts too.
- **Real people on the other end.** Hellem crosses the city with a radio and decides whether to trust you. Teo's group is trapped in the hospital.
- **A new rule every night:** a bridge that may fall, a power line that is not on the plans, a camera showing two versions of the same street, a tunnel the map hides, and, at last, a voice that argues with you.
- **Four endings, one of them hidden.** What you uncover during the week changes what you can do at the end.

About 3–4 hours for a first week. Voices in Brazilian Portuguese; English text and subtitles.

_Por que assim:_ sem "a voz é a sua", sem "você não sai da sala", sem "o que você guardou é o que você usa" (hoje isso vale só para o final oculto) e sem "4–6 h". "Muda o que você consegue fazer" é verdade: o final oculto e as falas do ENSAIO dependem da semana. "Uma das fitas foi gravada amanhã" vende o mistério do tempo sem entregar de quem é a voz.

### Tags (nesta ordem; as primeiras pesam mais)

Psychological Horror, Investigation, Mystery, Detective, Story Rich, Atmospheric, First-Person, Multiple Endings, Choices Matter, Sci-fi, Thriller, Puzzle, Dark, Singleplayer, Short.

- **Tirar:** "Free to Play" (se for pago) e "Simulation" (atrai quem quer simulador e vai se frustrar).
- **"Time Loop":** vende muito (público do Outer Wilds), mas entrega a gaveta da noite 3. Fica a critério do Allan; eu deixaria de fora no lançamento.
- **Não usar:** "Survival Horror", "Jump Scare", "FNAF-like".

### Arte e mídia

- **Capa:** sem a silhueta na porta. O Quadro de Sinais com o cartão "NÃO BATE:" aceso, ou a CAM-04 em tela dividida (o bonde inteiro e o bonde em chamas).
- **Screenshots, nesta ordem:**
  1. o quadro com "confirmado por 1 fonte" e "De onde veio?";
  2. a parede da linha do tempo;
  3. a CAM-04 queimando;
  4. a Hellem;
  5. o robô na galeria;
  6. a porta K-49;
  7. o laboratório.
- **Trailer:** os primeiros 5 s com o rádio e o quadro, não com o corredor escuro.
- **Demo do Dia 3** para o Next Fest.

### Preço (decisão do Allan)

Comparação com jogos parecidos, por preços de lista aproximados nos EUA; **conferir na loja antes de decidir**:

| Jogo | Preço | Duração | O que tem a mais / a menos que o DEAD AIR |
|---|---|---|---|
| Iron Lung | ~US$ 6 | ~1 h | Mais curto, autor conhecido |
| Her Story | ~US$ 6 | 2–3 h | Atriz em vídeo, sem 3D |
| Stories Untold | ~US$ 10 | 2–3 h | **O mais parecido** (operar máquinas, experimento, virada de identidade), feito por estúdio com nome |
| Mouthwashing | ~US$ 13 | 2–3 h | Viral, direção de arte autoral |
| The Operator | ~US$ 15 | ~4 h | Investigação por sistemas, editora por trás |
| Killer Frequency | ~US$ 25 | 4–5 h | Rádio + terror, dublagem completa em inglês, equipe grande |
| Observation | ~US$ 25 | ~6 h | Operar a estação, estúdio conhecido |

**Recomendação: US$ 7,99**, com 10–15% de desconto no lançamento, demo gratuita e preço regional pela tabela sugerida da Valve no Steamworks (no Brasil, algo perto de R$ 25–30).

- Por que não mais: estúdio novo, assets de IA declarados (parte do público rejeita), inglês sem voz e 3 a 4 h. Acima de US$ 10, as avaliações cobram do jogo o padrão do Stories Untold e do The Operator.
- Por que não menos: o Quadro de Sinais e as noites 1 e 3 estão acima do nível de um jogo de US$ 5, e um preço baixo demais passa a imagem de "jogo de asset flip".
- **Atenção ao reembolso:** a Steam devolve o dinheiro com menos de 2 h de jogo. Num jogo de 3 a 4 h, as noites 1 e 2 precisam prender. A noite 1 prende; a 2 é a de risco.
- **Grátis (o plano atual de `STEAM.md`)** é defensável se o objetivo for portfólio e lista de desejos para o próximo jogo. Mas a taxa de US$ 100 não volta, e "grátis" atrai avaliações de quem não é o público.

### Outras pendências da página

- A página precisa ficar no ar como "Em breve" **pelo menos 2 semanas** antes do lançamento, e o ideal são meses, para juntar listas de desejos.
- Requisitos medidos num PC real (`STEAM.md` ainda diz "estimativa").
- Tirar o macOS de `DEAD_AIR.md`: não há depot de macOS.
- Tabela de idiomas: PT-BR com interface, áudio e legendas; EN com interface e legendas.

---

## 4. Problemas, por gravidade

### BLOQUEADOR

**B1. A noite 5 nunca foi jogada pela tela, e mudou muito desde a R3.**
- **Arquivos:** `m05/mission.json`, `m05/events.json`, `STATUS.md` (próxima tarefa 1), `PLAYTEST_03.md`.
- **O que mudou sem ser visto na tela:** o domínio que trava o Silêncio, as afirmações em sequência, a outra Hellem por 1 min real, as 19 falas sem voz e a noite agora com ~38 min.
- **Parte do programador (conta contra):** jogar a m05 pela tela com `dev/human_play.gd`, como foi feito com as noites 3 e 4, em pelo menos três caminhos:
  - Silêncio com 2 vitórias;
  - cortes com o domínio em 5 (o "held");
  - No Ar.
  - Registrar tudo no `PLAYTEST_03`.
- **Parte do Allan (não conta):** jogar de 1 a 5 e chamar 5 a 8 pessoas de fora. A build e o `PlaytestLog` ficam por minha conta.

### GRAVE

**G1. A página da Steam não mudou: spoiler, promessas que o jogo não cumpre e iconografia de FNAF.**
- **Onde:** `docs/STEAM.md` §5 (descrição curta, descrição longa, tags) e `dev/out/store/*` (capa de 13/10 com a silhueta).
- **Correção:** o texto da seção 3 deste relatório e a capa e screenshots novas. Escrever é meu; aprovar é do Allan.

**G2. Os textos de objetivo perderam informação que os playtests mostraram ser necessária, inclusive no modo "Completas".**
- **Onde:** `data/i18n/ui.csv`, chaves `obj.m01.*`, `obj.m02.*`, `obj.m03.*`, `obj.m04.*` e `obj.m05.*`. O objetivo também passou a vir **ligado por padrão** (`settings.gd`: `game/objective` = true).
- **Exemplos:**
  - `obj.m01.answer` dizia "sintonize 147,30 MHz e aperte RESPONDER AO CHAMADO"; agora diz "Um chamado no rádio. Tem alguém lá fora." É a **primeira ação do jogo**, dentro da janela de reembolso.
  - `obj.m03.timeline` não diz mais onde fica a parede nem que existe o CONFERIR.
  - `obj.m03.decide` dizia **quando** desarmar a SE-07 ("quando o Teo avisar que estão saindo"). Isso foi uma correção vinda do playtest (`b68ac09`) e se perdeu.
  - `obj.m05.choose` virou "Antes das 04:12. Tudo, ou nada.", e o jogador não sabe que o debate é obrigatório.
- **Correção mínima:**
  - "Sutis" fica com as frases novas, **menos na noite 1**, que é o tutorial e mantém as operacionais;
  - "Completas" volta aos textos antigos (estão no git), em chaves `obj.*.full`.

**G3. O clímax mistura voz e "babble": 19 falas do ENSAIO estão sem arquivo, mais 5 em outras noites.**
- **Onde:** `assets/audio/voice/pt_BR/`.
- **Falas sem arquivo:**
  - `m05.ensaio.focus_power`, `focus_robot`, `focus_tapes`, `focus_cameras`, `focus_board` e `focus_field`: o melhor momento do jogo, segundo a R3;
  - `m05.ensaio.offer_strong` e `offer_weak`;
  - `m05.ensaio.cut_station`, `cut_riser` e `cut_lab`;
  - `m05.ensaio.dying`, `broadcast_strong`, `broadcast_weak`, `strike`, `eco`, `d1`, `epi_loop` e `silent`;
  - nas outras noites: `m01.mara.wagon`, `m01.mara.safe`, `m01.mara.seen_on_tape`, `m03.teo.leaving_yard` e `m03.teo.leaving_late_yard`.
- **Por que pesa:** a mesma voz fala gravada e, na frase seguinte, vira chiado.
- **Correção:** gerar essas falas no mesmo pipeline do Chatterbox e anotar em `VOZES_ORIGEM.md`. Do lado do Allan, só ouvir e aprovar.

### MÉDIO

**M1. O cartão do fim mostra "DIA 1 — A PONTE NORTE".**
- **Onde:** `ending_card.gd:185-186` usa `menu.night` (agora "Dia %d") com o **índice do capítulo**, enquanto o menu (`main_menu.gd:223`) usa o `day` da missão. Erro criado pela troca de "Noite" por "Dia".
- **Junto:** `presence.night` ("Noite %d", `steam_service.gd:51`) mostra "Noite 1" para os amigos, enquanto o jogo diz "Dia 3".

**M2. A árvore de trabalho apaga 149 linhas do `docs/PLAYTEST_03.md`** (a seção inteira da noite 4).
- **Onde:** `git diff --stat docs/PLAYTEST_03.md`.
- **Correção:** restaurar antes do commit.
- **Junto:** as mudanças da R3 estão em 59 arquivos ainda sem commit, e `assets/audio/` (vozes da atriz incluídas) não está versionado. O ideal é LFS, ou pelo menos um backup.

**M3. A campanha só pesa no final oculto.**
- **Onde:** `m05/mission.json`, `debate.claims`.
- Por decisão consciente, as provas F valem. Com isso, o Silêncio sai com 2 vitórias só desta noite, e o No Ar com 3.
- **Correção mínima:** só o texto da loja (feito na seção 3).
- **Opcional, em dados:** os cartões C (da campanha) não podem ser queimados pelo ENSAIO, ou derrubam 2 pontos de domínio. Assim guardar compensa sem negar as provas desta noite.

**M4. Noite 2 com um caminho só, e a decisão não muda nada na noite.**
- **Onde:** `m02/events.json` e `CHAPTER_02.md`.
- **Correção:** a da tabela da seção 2.

**M5. Recomeçar a semana inteira para o final oculto.**
- **Onde:** `ending_card.gd` e `acts.send_d1.requires`.
- **Correção:** listar as peças que faltaram no cartão do fim.

**M6. O domínio do ENSAIO é invisível durante a noite.**
- **Onde:** `ensaio.hold` aparece só no cartão do fim.
- **Correção:** um medidor diegético no rádio, por exemplo a "força da portadora K" com 5 traços, que cai a cada afirmação vencida. Sem ele, perder o Silêncio parece injusto (Juul, `DIVERSAO.md`).

**M7. Inglês sem nenhuma voz.**
- **Onde:** `voice_lines.gd`.
- **Correção:** usar a voz em português com legenda em inglês.

**M8. Voz do operador sempre masculina.**
- **Onde:** `meta.voice_match_operator`, `tapes.k_loop_meta`, `sig.K7.*` e `end.transmission`.
- **Correção:** textos neutros e um filtro mais forte na voz.

**M9. As mecânicas novas aumentam a cara de FNAF e as tarefas de ir e vir.**
- **Onde:** `player_mind.gd` (lanterna de ~9 min e só no carregador; escuro → "dread" → alucinações que "chegam perto"), `panel_fire.gd` (fogo + extintor) e `data/anomalies.json` (batidas, cadeira virada, bilhete "Não se sente.").
- **O que é bom:** as anomalias respondem bem ao "nada acontece".
- **O risco:** energia curta + lanterna com bateria + escuro + vultos que se aproximam é a lista do FNAF.
- **Correção:**
  - garantir que nenhuma alucinação "ataca" ou encerra a noite;
  - a lanterna nunca acaba no meio de uma tarefa obrigatória;
  - nada disso vai para a capa nem para o trailer.

**M10. A duração e as plataformas prometidas estão erradas nos documentos.**
- **Onde:** `DEAD_AIR.md` ("4–6 horas", "macOS").
- **Correção:** alinhar com a loja: 3 a 4 h, Windows e Linux/Deck.

### MENOR

- **A outra Hellem dura ~1 min real e só na CAM-01** (`events.json` `the_other_one_gone`): mantê-la até ser vista uma vez.
- **"Desta vez você sabe"** sem o slide para quem falhou na noite 4: uma fala do ENSAIO com o protocolo (`m05.intro`, `lab.slide_3`).
- **Coda oculta:** "nunca teve" × "nunca precisou" (`end.antes.coda`, `end.antes.body`).
- **"CICLO 4/7"** continua fora de conta no rack da noite 2 (`tunnel.k_rack`, a R3 #6).
- **Conquistas** em `STEAM.md` §3 falam em "1ª noite", "2ª noite", enquanto o ENSAIO diz "terceira noite": usar "Dia 3", "Dia 4" ou os títulos.
- **[V] não funciona no console do robô** (`hellem_talk.gd:78`).
- **Comandos de campo não desligam cargas** (andar até a energia).
- **`STEAM.md` §4** lista `screenshot_*.png`, mas os arquivos são `shot_*.png`; e há só 7.

---

## 5. O que está forte (não mexer)

- **A noite 1 inteira e a noite 3** (CAM-04, CONFERIR, "Eu não tenho cicatriz").
- **O debate no ritmo do jogador**, e o ENSAIO voltando "pelos fios" quando o jogador só corta.
- **A noite 2 nova:** a Hellem segura a alavanca 20 s, e o "agora!" tem de cair num pulso de K. É uma ideia de verdade, de sistema, e diegética.
- **Dicas sutis** em três níveis, e o `k_duct_hint` fora.
- **A linguagem do quadro**, agora clara: "Quem contou", "Copiado de", "De onde veio?", "confirmado por 1 fonte". Isso tira o "ruído" que a R3 e o `DIVERSAO.md` apontavam.
- **A divulgação de IA**, honesta.
- **As anomalias silenciosas da estação:** a cadeira virada e o relógio parado em 23:47 são terror psicológico barato e eficaz.

---

## Resumo do veredito

- **O núcleo é bom e diferente.** O jogo melhorou desde a R3: o clímax agora exige raciocínio, a noite 2 tem uma ideia própria e as dicas não resolvem mais pelo jogador.
- **Para a loja, ainda falta o que depende de mim:**
  - a noite 5 jogada pela tela depois de tantas mudanças;
  - a página reescrita, sem o spoiler e sem a silhueta;
  - os objetivos que perderam informação de playtest;
  - as falas do clímax sem voz.
- **Lançado hoje, as avaliações prováveis seriam:**
  - "não sabia como atender o rádio";
  - "a voz do vilão some no meio";
  - "a capa promete susto";
  - "o final secreto exige jogar tudo de novo".

PRONTO PARA LOJA: NÃO

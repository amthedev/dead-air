# R5 — 5ª rodada: design, diversão e prontidão comercial

_17/10/2026. Revisor de design e comercial, olhando como um publisher. Não editei nada do projeto além deste arquivo e não abri janelas do Godot._

**Versão revisada:** commit `b8be443` (`origin/audio-realista`). Li tudo com `git show b8be443:<arquivo>` e `git diff 12d9e7b b8be443`, não da pasta local (que continua divergindo: HEAD local `2529907` e 131 arquivos modificados).

**O que li:** o meu `R4_design.md`; no `b8be443`: `docs/STEAM.md`, `docs/STATUS.md`, `docs/PLAYTEST_03.md`, `scripts/sim/simulation.gd` (`answerable_claims`, `_still_findable`, `_release_her_words`, `_say`), `data/missions/m05/mission.json` e `signals.json`, `data/missions/m04/events.json`, `data/nudges/m05.json`, `data/i18n/ui.csv`, `scripts/station/station.gd`, `dev/dead_time_nights.gd`, `tests/scenarios/test_dead_time.gd`, `tests/unit/test_clock_pacer.gd`. Olhei as imagens `dev/out/store/screenshot_1..5_*.png` (todas 1920×1080) e `main_capsule.png`.

---

## 1. Os pontos da R4: resolvidos?

| Ponto da R4 | Situação no `b8be443` | Resolvido? |
|---|---|---|
| **A1.** O relógio corria enquanto a Hellem mandava buscar a única prova da E3 | `answerable_claims()` agora conta também `_still_findable()`: prova `F…` desta noite ainda não achada (a gaveta 214 = F2, a fita K nova = F3) segura o relógio; a da Hellem (F5, F6) só com ela na estação e acordada; a do Teo (F1) só se ele não se perdeu na noite 3 e ainda não foi atendido; nada segura depois do Eco. Prova queimada não conta. | **Sim.** O caso exato que descrevi (E3 aberta, gaveta por abrir, cortes feitos) agora não fica "ocioso". As exceções (Hellem dormindo/fora, Teo perdido) evitam o problema contrário, de a noite nunca acelerar por uma prova impossível. Falta só um teste de unidade com esse caso exato (MENOR 1 abaixo). |
| **A2.** Noite 5 nunca percorrida de ponta a ponta | `PLAYTEST_03.md` tem a seção "Noite 5 de ponta a ponta, sem tela" e `test_dead_time.gd` roda 3 caminhos com uma campanha fraca (Hellem foi embora, Teo perdido, nada guardado): Silêncio com gaveta + fita nova (domínio 3); cortes sem debate → Operador "held"; parado → Operador. Todos com "nenhum trecho parado acima de 60 s". O Silêncio da campanha cheia já estava em `test_night_5_between_the_claims`, e o No Ar em `test_m05_dead_air.gd:197`. | **Sim.** A rodada também achou um caso de design real (campanha mais fraca, sem a K-49 cortada, não tem final bom), que foi registrado no `STATUS.md` como decisão do Allan. Foi exatamente para isso que eu pedi a rodada. |
| **A3.** Screenshots velhas, em português, sem o diferencial | 5 novas, 1920×1080, interface em inglês: quadro com conflito "DOESN'T ADD UP" aceso, Hellem na estação, banco de câmeras, fogo com o extintor, rádio. | **Em parte.** O mínimo da Steam está cumprido e o quadro de sinais finalmente aparece. Mas faltam o debate com o ENSAIO (o clímax e o gancho da página) e a CAM-04 com duas versões; o robô na Linha K também não aparece. O rádio aparece vazio e o fogo não convence. Detalhes em M1. |
| **A4.** `tapes.k_loop_meta` com "(masculina)" | `ui.csv:468`: "voz: não identificada" / "voice: unidentified". | **Sim.** |
| **A5.** Rascunho da página velho | `STEAM.md` §5 com a proposta R3b marcada "aguarda a aprovação do Allan": sem "você não sai da sala", sem a virada, "3 a 4 horas", idiomas corretos (voz PT, texto e legendas EN); conquistas por "Dia N (Nª noite)"; status "Dia 5 · 03:12"; tags sem "Simulation"; capa descrita sem a silhueta. | **Sim**, com duas sobras pequenas (MENOR 2). |
| **A6.** Noite 2 sem escolha que pese na própria noite | `data/missions/m02/events.json` não mudou neste commit. | **Não.** Médio, de gosto; não bloqueia. |
| **A7.** Tarefas e sustos no mesmo molde toda noite | `data/anomalies.json` e os `power.json` não mudaram. | **Não.** Médio; é a crítica "repetitivo" mais provável nas resenhas, mas não impede vender. |
| **MENOR 1 (R4).** `nudge_e2_2` aponta para a confissão recusada | `data/nudges/m05.json`, grupo `e2`: sem condição de confiança nem `carry.confessed`. | **Não.** |
| **MENOR 2 (R4).** Uma fala só para prova queimada | `m05/mission.json:139`: `"burn_line": "m05.ensaio.burn"`, única. | **Não.** |
| **MENOR 3 (R4).** Outra Hellem sem alerta com a CAM-01 desligada | `scripts/city/bridge_east.gd` não mudou. | **Não.** |
| **MENOR 4 (R4).** Pasta local fora do `origin` | Continua (HEAD local `2529907`, 131 arquivos modificados). | **Não** (processo). |
| **Rádio portátil ensinado uma vez** | Agora por jogador (`Settings "game/taught_walkie"`), e o timer não corre com o jogo pausado. | **Sim.** |
| **Aviso de fogo apagado** | `fire.out`: "O fogo apagou. {focus_exit} larga o extintor; o painel pode ser religado." com a tecla formatada. | **Sim.** Fecha o ciclo do extintor sem o jogador ficar com ele na mão sem saber. |
| **Extra (R4 mecânicas)** | A Hellem dormindo não ouve a fita da noite 4 (`m04/events.json`, `hellem_hears`); falas que só reagiam somem depois de 10 min (`HELD_STALE`); até as respostas diretas dela esperam ela acordar. | **Bom.** Tira a cena absurda de ela acordar e despejar meia hora de falas de uma vez. |

---

## 2. A curva das 5 noites

Neste commit só as noites 4 e 5 mudaram, e para melhor. A curva continua a mesma da R4:

| Noite | Risco |
|---|---|
| 1 | **Baixo.** |
| 2 | **Médio.** Caminho único, a escolha não pesa na própria noite (A6). Cai dentro das 2 h de reembolso. |
| 3 | **Baixo.** A melhor noite. |
| 4 | **Baixo.** A Hellem dormindo não reage mais à fita. |
| 5 | **Baixo-médio.** O relógio não atropela mais quem está indo buscar a prova, e uma campanha fraca ainda chega ao Silêncio com as provas da própria noite. O único buraco é a campanha mais fraca de todas, sem final bom, e isso é decisão de design do Allan (`STATUS.md`). |

---

## 3. O que ainda falta do lado do programador

Não há nada **GRAVE** ou **ALTO**.

### MÉDIO

**M1. As screenshots ainda não vendem o clímax nem o que o jogo tem de único.**
- **Onde:** `dev/out/store/screenshot_*.png`.
- **O que está bom:** inglês, 1920×1080, o quadro com "DOESN'T ADD UP" (a melhor das cinco; deve ser a primeira) e a Hellem dando rosto humano ao jogo.
- **Problemas:**
  - **Nenhuma mostra o debate com o ENSAIO** (afirmação na tela, domínio, "Papel não tem pulso."). É o gancho da página ("a voice that argues with you") e o que separa o jogo de um FNAF. **Falta também a CAM-04 com as duas versões** e o robô.
  - **`screenshot_5_radio.png`** mostra duas telas de CRT quase vazias ("SIG ........", "WAIT (toggle)"). Para quem não conhece o jogo, não diz nada. Além disso, a moldura da tela da esquerda tem a malha esticada/serrilhada, que se vê em tamanho cheio.
  - **`screenshot_4_fire.png`:** as chamas parecem gotas laranja translúcidas, soltas na frente do painel. A luva ocupa um quarto da tela e o extintor quase não se vê. Numa loja, um fogo que parece falso pesa mais contra do que a falta de um fogo.
  - **Quatro de cinco são do Dia 3**, com o mesmo objetivo no canto ("Explore the station... around 03:02"). Parece que o jogo inteiro é a primeira meia hora.
  - **`screenshot_2_hellem.png`:** pose dura (punhos fechados, olhar para o chão). Uma Hellem falando, ou no rádio, ou diante do quadro venderia mais.
- **Correção:** trocar a 5 pelo debate da noite 5 (afirmação + domínio + resposta), trocar a 4 pela CAM-04 em duas versões (ou o robô na Linha K) e esconder o objetivo repetido nas capturas. O fogo pode ficar para o trailer. A escolha final é do Allan.

**M2 (era A6).** Noite 2 sem escolha que pese na noite. `data/missions/m02/events.json`. Não bloqueia.

**M3 (era A7).** Mesmas tarefas e sustos toda noite. `data/anomalies.json`, `power.json`. Não bloqueia.

### MENOR

1. **Falta o teste do caso exato do A1.** `tests/unit/test_clock_pacer.gd`: o teste novo usa E2 + C5. Falta um com "E3 aberta, F2 não descoberto, cortes feitos → `ClockPacer.idle()` falso" e outro com "Hellem dormindo e E2 só com F6 → idle verdadeiro". A lógica está certa no código; é só proteção contra regressão.
2. **`STEAM.md` com sobras:** o cabeçalho diz "Atualizado em 13/10/2026"; a §2 diz "O jogo é **gratuito**" e "Preço: gratuito" como fato, enquanto a §5 diz que o preço é do Allan e "Free to Play só se o Allan decidir". Deixar a §2 como "a decidir". `STATUS.md:16` ainda diz que o texto da página "hoje entrega a virada da noite 4", o que não vale mais.
3. **`nudge_e2_2`** aponta para a confissão que a Hellem pode ter recusado (`data/nudges/m05.json`, grupo `e2`).
4. **Uma fala só para prova queimada** (`m05.ensaio.burn`).
5. **Outra Hellem sem alerta** com a CAM-01 desligada (`scripts/city/bridge_east.gd`).
6. **Pasta local fora do `origin`**: alinhar antes de qualquer commit desta máquina.
7. "LINHA NORTE" aparece sem tradução na CAM-03 em inglês (`ui.csv: cam.place.cam03`). É nome próprio e está coerente com as falas; só aviso que, na screenshot, parece texto esquecido.

---

## 4. O que está forte (não mexer)

- **A correção do A1** está bem pensada: segura o relógio só pela prova que ainda dá para achar *de verdade* (Hellem acordada, Teo vivo, antes do Eco).
- **A rodada da noite 5 com campanha fraca:** mostra que a semana pesa, mas que uma noite bem jogada ainda salva. Ela achou o caso sem final bom e o deixou para o Allan decidir.
- **A Hellem acordando** só com o que ainda faz sentido dizer.
- **O texto da página** (§5 do `STEAM.md`): honesto, sem spoiler, com idiomas e duração certos. "One of the tapes was recorded tomorrow" é um ótimo fecho.
- **A capa sem figura** (`main_capsule.png`): limpa, o logo se lê, a cadeira vazia diante do rádio combina com o nome.
- **O quadro de sinais na screenshot 1:** mostra a mecânica em uma imagem.

---

## 5. Depende do Allan (não conta contra o veredito)

- Jogar a campanha de 1 a 5 pela tela, incluindo a noite 5 com uma campanha fraca.
- **Decidir a campanha mais fraca da noite 5** (sem a K-49 cortada e sem a Hellem): fica sem final bom ("cada noite pesa") ou ganha uma saída (por exemplo, o robô corta as soldas). Se ficar como está, recomendo que o cartão do fim diga claramente que o poço estava soldado desde a noite 4, para o jogador não achar que é bug.
- Aprovar o texto da página, as tags, a capa, as screenshots e o preço (gratuito ou pago; recomendo US$ 7,99 se o objetivo for vender, ou grátis se for portfólio).
- O botão "Repetir o Dia N" no fim da noite 5.
- Steamworks, App ID, conquistas, questionários de IA e de classificação, termo da atriz e publicação.

---

## Veredito

- Os dois pontos que seguravam a R4 foram resolvidos: o **A1** (o relógio não atropela mais quem vai buscar a prova) e o **A2** (a noite 5 foi percorrida de ponta a ponta com uma campanha fraca, e isso está registrado). O **A4** também está feito, e o **A5** quase todo.
- O **A3** foi feito pela metade. As screenshots cumprem o mínimo da Steam e estão em inglês, mas ainda não mostram o debate, que é o melhor argumento de venda. Classifico como **MÉDIO**: dá para publicar a página com elas, mas a conversão vai ser menor do que poderia. Trocar duas imagens é trabalho de uma tarde.
- Os demais pontos (noite 2, repetição de tarefas, falas menores) são de gosto e não impedem vender.
- Não sobra nada GRAVE do lado do programador. O que falta para a página ir ao ar é do Allan.

PRONTO PARA LOJA: SIM

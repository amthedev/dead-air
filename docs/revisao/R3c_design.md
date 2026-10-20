# R3c — 3ª rodada: design, diversão e prontidão comercial

_17/10/2026. Revisor de design e comercial, olhando como um publisher que decide se o jogo vende na Steam. Não editei nada do projeto além deste arquivo e não abri janelas do Godot._

**Versão revisada:** commit `63c368f`, que só existe em `origin/audio-realista`. Li tudo extraído desse commit (`git archive`), não da pasta de trabalho (veja MENOR 1).

**O que li:**
- `CLAUDE.md`, `DEAD_AIR.md`, `docs/HISTORIA.md`, `CHAPTER_02..05.md`, `STEAM.md`, `STATUS.md`, `PLAYTEST_03.md` e o meu `R3b_design.md`;
- `data/missions/m01..m05`, `data/nudges/m05.json`, `data/anomalies.json` e os CSVs de `data/i18n/`;
- os scripts tocados no commit: `objective_hint.gd`, `ending_card.gd`, `voice_lines.gd`, `radio_console.gd`, `simulation.gd`, `event_scheduler.gd`, `sim.gd`, `steam_service.gd` e `save_system.gd`;
- a capa em `dev/out/store/`.

**O que conferi por contagem:**
- toda chave de fala citada nos dados (`mara_say`, `teo_say`, `ensaio_say`, `*_line`) contra os arquivos de voz do commit;
- as condições de cada afirmação do ENSAIO contra as fontes de cada prova.

Não rodei a simulação: a pasta de trabalho não é o `63c368f`, e o resultado não valeria para a versão revisada.

---

## 1. As mudanças desde a R3b: resolveram? criaram outro problema?

| Mudança | Resolveu o ponto da R3b? | Problema novo |
|---|---|---|
| **Objetivos completos de volta** (`obj.*.full` em `ui.csv`; `ObjectiveHint.line()`), usados em "Completas" e sempre na noite 1 | **Sim.** O "sintonize 147,30 e aperte RESPONDER" voltou para a noite 1, e o `obj.m03.decide.full` voltou a dizer **quando** desarmar a SE-07. "Sutis" continua só apontando. | **Sim, um pequeno e barato.** `obj.m01.wait_call.full` diz "A Hellem deve chamar no rádio por volta das 03:02". Na noite 1 essa frase está **sempre ligada**, e aparece **antes** do primeiro contato, quando ela se apresenta ("meu nome é Hellem", `m01.mara.contact_1`). Isso estraga a primeira cena do jogo e diz uma hora que o operador não teria como saber. Veja MÉDIO 1. |
| **Cartão do fim da noite 5 lista o que faltou** (`end.m05.missing`, `end.piece.*`, `ending_card.gd: missing_pieces`) | **Em parte.** Agora o jogador sabe **o que** faltou e **em que dia**, sem precisar de guia. | (a) Diz o quê, mas não **como** guardar ("o gravador da Hellem (dia 3)": guardar como?). (b) Continua obrigando a **refazer a semana inteira**: o cartão da noite 5 só oferece "Repetir esta noite" e "Começar a semana de novo", e o menu não tem seleção de capítulo, por decisão do Allan. Veja MÉDIO 3. |
| **Rádio diz se o domínio basta para voltar pelos cortes** (`radio.hold_strong/weak`, com o limite `hold > 3` igual à regra do Silêncio) | **Sim.** O medidor que eu pedia (M6) agora existe e explica o que significa. O limite bate com `outcome_rules`. | Menor: o texto fala só dos cortes. Para o **No Ar** o limite é outro (≤ 2; com 3 ou mais, `eco_strike` derruba a transmissão). Com domínio 3 o rádio diz "fraco demais", e o jogador pode achar que já pode transmitir. Veja MENOR 3. |
| **Inglês toca a voz em português com legenda** (`voice_lines.gd`, `ORIGINAL = pt_BR`; legendas ligadas por padrão) | **Sim.** É o melhor arranjo possível sem dublagem, e é normal no gênero. | Nenhum. Falta só declarar na tabela de idiomas da Steam (EN: interface e legendas; áudio só em PT). Isso é do Allan. |
| **As 24 falas sem voz foram geradas** | **Sim.** Conferi: toda fala citada nos dados tem arquivo em `voice/pt_BR/`, menos `m05.ensaio.silent`, que é "..." de propósito. O clímax inteiro tem voz. | Nenhum nos dados. A qualidade das tomadas do Chatterbox no clímax só se avalia ouvindo (Allan). |
| **Dia certo no cartão e na presença da Steam** (`ending_card.gd` e `steam_service.gd` usam o `day` da missão; `presence.night` = "Dia %d") | **Sim.** | Nenhum. |
| **Outra Hellem na CAM-01 de 03:25 a 03:35** (`m05/events.json`, `the_other_one_gone`) | **Quase.** São 10 min de jogo (~5 min reais com `time_scale` 2). A falsa chamada diz "estou na ponte", o que já leva o jogador à CAM-01. | Continua sem alerta no banco de câmeras. Quem desligou a CAM-01 para o amplificador (6 U de 12) não vê nada. Ficou menor. |
| **Coda do final oculto alinhada** (`end.antes.coda`: "não há ninguém de turno na RK-7") | **Sim.** Não contradiz mais o corpo ("nunca precisou de operador"). | Nenhum. |
| **Noite 5 não se dá por resolvida com afirmação aberta ou por vir** (`settled_when`/`idle_when` com `event.claim_E5` e nenhuma `claim.* = open`; `sim.gd pace()`) | **Sim**, para o problema da R2b: o jogo não acelera mais o relógio por cima de uma afirmação que o jogador ainda pode responder. | **Sim, um problema médio-grave.** Uma afirmação só fecha quando é vencida (`simulation.gd:_counter`); não há expiração nem desistência. Se o jogador **não tem nenhuma prova possível** para ela, a noite **nunca** fica resolvida. Veja GRAVE 2. |
| **Aviso de painel quente e explicação do extintor** (`fire.hot`, `ext.how`) | **Sim.** O fogo deixa de ser punição sem aviso, e o "como usar" aparece na hora certa. | Nenhum. O ciclo desarme → fogo → extintor continua sendo uma tarefa repetida em toda noite (veja a seção 3). |

---

## 2. Pontos abertos, reavaliados

| Ponto | Situação agora | Gravidade | Correção mínima de maior efeito |
|---|---|---|---|
| **Noites 2 e 4 "siga instruções"** | **Sem mudança** desde a R3b (`m02/events.json` só ganhou `breaker_wont`; `m04` não mudou). Na noite 2 o caminho até a Sala K continua único, e a escolha (cortar, isolar ou ignorar) não muda nada na própria noite. A noite 4 é de habilidade (direção, bateria, repetidores), e isso basta. | **Médio** (noite 2). Ela cai dentro das 2 h de reembolso. | Fazer a escolha pesar **antes das 04:12**, só com dados em `m02/events.json`: **isolar** apaga a CAM-03 pelo resto da noite; **cortar** faz o ENSAIO falar uma vez no alto-falante ("...ainda não"). São duas linhas de evento e uma fala com voz. |
| **Telegrafar a virada** | **No jogo, resolvido** (`meta.voice_match_operator` neutro; o menu mostra "147,30 / REGISTRO ABERTO"). **Na loja, nada mudou:** `STEAM.md` §5 ainda diz "a voz que responde no rádio é a sua", "Você não sai da sala", e as tags trazem "Simulation" e "Free to Play". | Alto na loja; o texto final é do Allan (veja "Depende do Allan"). | Pôr a proposta da R3b §3 no `STEAM.md` como rascunho para o Allan aprovar. |
| **Recomeçar a semana** | **Em parte.** A lista do que faltou existe; refazer tudo, não. | **Médio.** A conquista `ALL_ENDINGS` obriga a jogar a semana inteira de novo (3 a 4 h). | (1) Dizer o "como" em cada `end.piece.*`, numa oração curta. (2) **Decisão do Allan:** um botão "Repetir o Dia N" no cartão da noite 5, só para o dia da primeira peça que faltou. O `SaveSystem.world_before()` já monta o mundo de cada dia a partir dos anteriores, então é pouco código. Isso não é seleção de capítulo; é um atalho de reparo. |
| **Voz do operador masculina** | **Sem mudança.** `meta.voice_match_operator` ("voz masculina"), `sig.K7.short/note` ("voz de homem") e `end.transmission` ("Voz de homem"). | **Médio.** Para quem escolhe um nome feminino, a virada "soa como você" se desfaz no texto. | Barato e só de texto: trocar as quatro chaves por "uma voz" / "voz que você quase reconhece". O timbre clonado do Allan fica; o ENSAIO já tem filtro de rádio. |
| **Repetição de falas** | Melhorou: a confissão protegida e o ENSAIO morrendo não "ganha força" nem repete a briga. **Sobra:** uma única fala para todo erro (`m05.ensaio.dodge`) e uma única para toda prova queimada (`m05.ensaio.burn`). Quem testa provas ouve "Isso não prova nada... Você sempre tenta" três ou quatro vezes seguidas, justo no clímax. As nudges da Hellem (`m05.mara.nudge_e2_2`) também apontam para provas que ela mesma se recusou a dar (confiança < 60). | **Médio** (é o clímax). | `dodge_line` por afirmação: o código já lê `rule.dodge_line` (`simulation.gd:_counter`). São 5 falas novas no mesmo pipeline de voz. Para a Hellem, uma condição `trust_gte` na `nudge_e2_2`. |
| **Cara de FNAF** | **No jogo, parecido com a R3b:** a lanterna com bateria, o escuro → "dread" → vultos e as batidas. O vulto agora aparece só contra alguma luz, o que é melhor. **Na loja, igual:** a capa (`dev/out/store/main_capsule.png`, de 13/10) ainda tem **a silhueta parada na porta** atrás da cadeira, o símbolo exato do FNAF. | **Grave na loja** (atrai o público errado, que vai escrever "nada acontece"); médio no jogo. | Refazer a capa e a 1ª screenshot com o Quadro de Sinais ou a CAM-04 em tela dividida. A captura é do programador; a aprovação, do Allan. |

---

## 3. A curva das 5 noites (lida nos dados)

Pelo caminho mínimo da R3b (quem já sabe tudo): noite 1 = 9 min, noite 2 = 9, noite 3 = 27, noite 4 = 7, noite 5 = ~38. Na primeira vez, o total fica em 3 a 4 h.

| Noite | Ideia nova | Risco de enjoar ou repetir |
|---|---|---|
| 1 — Ponte Norte | A fonte de cada sinal; guiar a Hellem | Baixo. É a melhor porta de entrada, mas o objetivo da noite 1 entrega o nome dela antes da hora (MÉDIO 1). |
| 2 — Energia fantasma | Amperímetro, teste a dois, pulso de K | **O trecho mais arriscado.** Tem caminho único, a escolha não pesa na noite, e as cargas fantasmas mandam o jogador à sala de energia a cada desarme. Cai dentro da janela de reembolso. |
| 3 — CAM-04 | Linha do tempo, duas versões da rua | Baixo. É a melhor noite. É longa (27 min no mínimo), mas cheia. |
| 4 — Linha K | Robô, repetidores, bateria, laboratório | Baixo-médio. É curta e serve de respiro depois da 3, o que é bom. Mas a virada fica atrás de uma navegação de robô; quem falha não vê o slide do protocolo. |
| 5 — Dead Air | O debate com o ENSAIO | **Médio.** O debate é bom. Já os cortes são tarefas de ir e vir que repetem a semana: o robô refaz a galeria da noite 4 até o laboratório, e a S-49 é a mesma da noite 2. A fala única do ENSAIO para erros repete. E o caso de GRAVE 2 deixa o fim da noite sem ritmo para os jogadores mais fracos. |

**O que se repete na semana inteira (cansa na terceira vez):**
- **Gerenciar energia → disjuntor → (agora) fogo e extintor**, em todas as noites. Na 1ª vez é tensão; na 4ª, é tarefa. Correção mínima: 1 U a mais nas noites 4 e 5, ou deixar os comandos de campo **desligarem** cargas.
- **As anomalias da estação seguem o mesmo molde** (`data/anomalies.json`): batidas na parede aos 240, 300 e 200 s de jogo real nas noites 2, 3 e 4, e cadeira virada nas noites 2 e 4. Na noite 4 o jogador já espera a batida no 4º minuto. Correção: na noite 4, trocar a batida por outra anomalia (o bilhete, ou o relógio de novo parado em outra hora) e deixar a hora mais solta.
- **A abertura da noite 5**: seis falas do ENSAIO seguidas (`open`, `past_m01..04`, `tonight`) em cerca de 1 min e meio real. É aceitável como monólogo de cena, e é a recompensa da campanha (cita as escolhas reais). Não mexer.

**Nada na curva pede corte de conteúdo.** O problema é de textura (tarefas iguais em todas as noites), não de estrutura.

---

## 4. Problemas, por gravidade

### GRAVE

**G1. A noite 5 ainda não foi jogada pela tela pelo programador, e mudou de novo.**
- **Onde:** `docs/PLAYTEST_03.md` tem as noites 2, 3 e 4 "como pessoa", mas não a 5. A R3b pediu isso (era o B1, parte do programador).
- **O que mudou desde então:** a regra de "resolvida", as falas novas e o aviso do painel.
- **Correção:** jogar a m05 com `dev/human_play.gd` em pelo menos quatro caminhos e registrar no `PLAYTEST_03`:
  1. Silêncio com 2 vitórias;
  2. cortes com o domínio em 5 ("held");
  3. No Ar;
  4. **campanha fraca:** a Hellem fora da estação, sem peças guardadas e com o Teo perdido.
- O caso 4 teria mostrado o G2.

**G2. Uma afirmação sem resposta possível deixa o fim da noite 5 sem ritmo e sem saída clara (criado pela última correção).**
- **Onde:** `m05/mission.json` (`settled_when`, `idle_when`), `scripts/autoload/sim.gd` (`pace()` exige `open_claims().is_empty()`), `simulation.gd` (`open_claims`, `_counter`) e `data/nudges/m05.json`.
- **O caso:**
  - a E2 só aceita `C5` (confissão guardada), `F6` (confissão desta noite, só com a Hellem na estação e confiança ≥ 60) ou `C4` (vídeo ou fita do laboratório);
  - quem falhou na noite 4 e perdeu a Hellem (ou tem confiança < 60) **não tem como responder à E2**;
  - a E2 abre às 03:05 e **fica aberta até o fim**.
- **O que acontece:**
  - a noite nunca fica "resolvida": "ESPERAR O ECO" (`radio.wait_eco`) nunca aparece, nem a nota `note.night_settled`;
  - o relógio não acelera sozinho em nenhum momento entre 03:05 e 04:12 (até 33 min reais);
  - a Hellem, se estiver lá, insiste "Se você tem o que eu te contei..." sobre algo que ela não contou.
- **Quem sofre:** justo o jogador que teve a semana mais difícil, no clímax. O "AGUARDAR" manual existe, mas nada diz que não há mais o que fazer.
- **Correção mínima:** no ritmo e no "resolvida", contar como aberta só a afirmação que **ainda tem prova possível** (algum cartão de `accept` descoberto ou ainda por descobrir, e não queimado). Uma alternativa de mais efeito dramático: quando a afirmação seguinte chega, a anterior não respondida "fica com ele", com uma fala do ENSAIO ("Essa eu guardo.") e +0 de domínio.

**G3. A capa da loja tem a silhueta na porta.**
- **Onde:** `dev/out/store/*` (13/10).
- **Por que pesa:** é o primeiro e às vezes o único contato do comprador. Promete o susto que o jogo não tem (FNAF) e esconde o que ele tem de único (o quadro, a CAM-04).
- **Correção:** nova captura com o Quadro de Sinais ("NÃO BATE:" aceso) ou a CAM-04 dividida, mais o logo. A captura é do programador; a escolha final, do Allan.

### MÉDIO

**M1. A noite 1 entrega o nome da Hellem e a hora da chamada antes do primeiro contato.**
- **Onde:** `ui.csv`, chave `obj.m01.wait_call.full` ("A Hellem deve chamar no rádio por volta das 03:02"). Na noite 1 essa chave está sempre ativa (`objective_hint.gd: line()`).
- **Correção:** "Explore a estação. Fique de ouvido no rádio." (sem nome e sem hora). O `obj.m01.answer.full` pode continuar, porque vem depois de ela dizer o nome.

**M2. A noite 2 tem caminho único, e a decisão não pesa na noite.**
- **Onde:** `m02/events.json`.
- **Correção:** a da seção 2.

**M3. O final oculto ainda exige refazer a semana; a lista não diz como guardar cada peça.**
- **Onde:** `end.piece.*` em `ui.csv` e `ending_card.gd`.
- **Correção:** o "como" no texto; o botão "Repetir o Dia N" fica para o Allan decidir.

**M4. A voz do operador é sempre de homem no texto.**
- **Onde:** `meta.voice_match_operator`, `sig.K7.short`, `sig.K7.note` e `end.transmission`.
- **Correção:** texto neutro.

**M5. O clímax repete a mesma fala de erro e de prova queimada.**
- **Onde:** `m05.ensaio.dodge` e `m05.ensaio.burn`; `debate.claims.*` sem `dodge_line`.
- **Correção:** uma `dodge_line` por afirmação, com voz.

**M6. As tarefas de ir e vir repetem em todas as noites** (energia, disjuntor, fogo; galeria do robô na noite 5; batidas no mesmo minuto).
- **Onde:** `power.json` de cada noite e `data/anomalies.json`.
- **Correção:** a da seção 3.

### MENOR

1. **O repositório local está fora de sincronia com a versão revisada.**
   - O `audio-realista` local (HEAD `2529907`) está 9 commits à frente e 31 atrás de `origin/audio-realista`, com mais de 60 arquivos modificados sem commit.
   - A pasta de trabalho **não é** o `63c368f`. Por exemplo, faltam nela `end.fora_de_alcance.*.battery`, e `scripts/sim/panel_fire.gd` e outros arquivos não estão no índice.
   - **Risco:** um commit feito daqui pode desfazer correções das rodadas 1 e 2. Alinhar com o `origin` antes de qualquer commit.
2. **`DEAD_AIR.md`** ainda diz "4–6 horas" e "macOS" (linhas 6–7). O certo é 3 a 4 h, Windows e Linux/Deck.
3. **O rádio só fala do limite dos cortes** (`radio.hold_strong/weak`). Acrescentar o limite da transmissão: "≤ 2: uma transmissão aguenta o Eco".
4. **Outra Hellem sem alerta no banco de câmeras** (`bridge_east.gd:140`). Com a CAM-01 desligada, ninguém a vê.
5. **Conquistas em `STEAM.md` §3** falam em "1ª noite", "2ª noite", enquanto o jogo diz "Dia 3", "Dia 4".
6. **`m05.mara.nudge_e2_2`** sai mesmo quando a Hellem se recusou a confessar.

### Depende do Allan (não conta contra o veredito)

- Jogar a campanha de 1 a 5 pelo menu (`STATUS.md`, próxima tarefa 1) e ouvir as 24 falas novas do Chatterbox, principalmente o clímax.
- Aprovar o texto da página (proposta pronta na `R3b_design.md` §3: sem "a voz é a sua", sem "você não sai da sala", sem "Free to Play" e sem "Simulation"; "3 a 4 horas"; EN com interface e legendas, áudio em PT).
- Aprovar a capa nova.
- Preço: recomendo US$ 7,99 (veja a R3b), ou grátis, se o objetivo for portfólio.
- Decidir o botão "Repetir o Dia N" no fim da noite 5, que contraria o "sem seleção de capítulo".
- Conta Steamworks, App ID, conquistas, questionário de IA, termo de cessão da atriz e publicação.

---

## 5. O que está forte (não mexer)

- **As noites 1 e 3 e o debate da noite 5 no ritmo do jogador.** O "Eu não estou nos fios" ficou ainda melhor agora que o rádio diz o que o domínio significa.
- **Objetivos em dois níveis bem resolvidos:** "Sutis" aponta, "Completas" ensina, e a noite 1 sempre ensina.
- **Voz completa no clímax, e o inglês com a voz original e legenda.** O melhor ativo do jogo agora chega a todos.
- **O cartão do fim da noite 5** fala com o jogador sobre a semana dele: quem estava ao lado, o domínio e o que faltou.
- **O aviso antes do fogo:** sistema justo (a causa vem antes do efeito).

---

## Resumo do veredito

- **O que já está no nível de loja:** o jogo melhorou de verdade nesta rodada. Os três pontos mais caros da R3b estão resolvidos: objetivos, vozes faltando e o inglês.
- **O que ainda falta, e é do programador:**
  - **a noite 5 nunca foi jogada pela tela.** A última correção criou nela um caso em que o clímax perde o ritmo para o jogador mais fraco (G2), e um playtest headless da "campanha fraca" teria pego isso;
  - **a capa ainda vende FNAF** (G3).
- **Três correções baratas e de muito efeito:**
  - o objetivo da noite 1 sem o nome da Hellem;
  - as falas de erro do ENSAIO variadas;
  - os quatro textos de "voz de homem" neutros.
- Com G1, G2 e G3 feitos e a página aprovada pelo Allan, eu diria SIM.

PRONTO PARA LOJA: NÃO

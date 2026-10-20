# R4 — 4ª rodada: design, diversão e prontidão comercial

_17/10/2026. Revisor de design e comercial, olhando como um publisher. Não editei nada do projeto além deste arquivo e não abri janelas do Godot._

**Versão revisada:** commit `12d9e7b` (`origin/audio-realista`). Li tudo com `git show 12d9e7b:<arquivo>` e `git diff 63c368f 12d9e7b`, não da pasta de trabalho, que diverge.

**O que li:** o meu `R3c_design.md`, `CLAUDE.md`, `DEAD_AIR.md`, `docs/STEAM.md`, `docs/STATUS.md`, `docs/PLAYTEST_03.md`, `data/missions/m05/*`, `data/nudges/m05.json`, os CSVs de `data/i18n/`, os scripts tocados no commit (`simulation.gd`, `sim.gd`, `clock_pacer.gd`, `ending_card.gd`, `station.gd`) e os testes novos. Olhei as imagens `dev/out/store/main_capsule.png`, `header_capsule.png`, `small_capsule.png`, `vertical_capsule.png` e `shots_sheet.png`.

Não rodei a simulação (a pasta de trabalho não é o `12d9e7b`). O ponto A1 abaixo é lido no código e nos dados, com a linha exata.

---

## 1. Os pontos da R3c: resolvidos?

| Ponto da R3c | Situação no `12d9e7b` | Resolvido? |
|---|---|---|
| **G1.** Noite 5 nunca jogada pelo programador (4 caminhos, incluindo a "campanha fraca") | `PLAYTEST_03.md` continua sem a noite 5. Não há teste de cenário da campanha fraca de ponta a ponta; só o teste de unidade `test_clock_pacer.gd: test_night_5_waits_for_each_claim_to_be_answered`, que liga flags à mão. | **Não.** Jogar pela tela é do Allan, mas a rodada headless dos 4 caminhos (`dev/human_play.gd`, `dev/dead_time_nights.gd`) é do programador. Ela teria achado o A1. |
| **G2.** Afirmação sem prova possível segurava o fim da noite 5 | `answerable_claims()` em `simulation.gd` e a flag `claims.answerable` em `settled_when` e `idle_when`. Uma afirmação sem prova **já descoberta** não segura mais a noite. O relógio corre depois dos cortes mesmo com o domínio alto, e o cartão explica (`end.operador.other.held`). | **Sim, para o caso que eu descrevi** (E2 sem a Hellem). **Mas abriu um buraco:** só conta prova já descoberta, não a que ainda dá para achar nesta noite. Veja A1. |
| **G3.** Capa com a silhueta na porta (cara de FNAF) | As capas novas (17/10) mostram o console de rádio, a cadeira vazia e a porta com luz vermelha, sem figura. O logo se lê bem até na `small_capsule`. | **Sim.** A capa não promete mais susto de porta. Ela também não mostra o que o jogo tem de único (quadro de sinais, CAM-04), mas a cadeira vazia diante do rádio é honesta e combina com o nome. A tela do rádio diz "147,30 MHz SEM PORTADORA" em português; na página em inglês isso é um detalhe pequeno. Aprovar é com o Allan. |
| **M1.** Objetivo da noite 1 dava o nome da Hellem antes da hora | `obj.m01.wait_call.full`: "Fique de ouvido no rádio: alguém deve chamar por volta das 03:02." | **Sim.** |
| **M2.** Noite 2 com caminho único; a escolha não pesa na noite | `m02/events.json` não mudou. | **Não.** |
| **M3.** A lista do que faltou não dizia como guardar cada peça | `end.piece.*` agora dizem o "como" ("ela o guarda se confiar em você", "escute perto de 151", "toque-a no gravador de fita"...). | **Sim** (a parte do programador). O botão "Repetir o Dia N" fica com o Allan. |
| **M4.** Voz do operador sempre de homem | `meta.voice_match_operator`, `sig.K7.short`, `sig.K7.note` e `end.transmission` estão neutros. | **Quase.** Sobrou uma: `tapes.k_loop_meta` (`ui.csv:468`) ainda diz "voz: não identificada (masculina)". É justo a ficha da fita K, a peça da virada. Veja A4. |
| **M5.** Uma fala de erro para tudo no clímax | `dodge_line` própria para E1 a E5 (`m05.ensaio.dodge_E1..E5`), com voz (`assets/audio/voice/pt_BR/m05.ensaio.dodge_E*.ogg`). As falas são boas e respondem ao conteúdo de cada afirmação ("Papel não tem pulso."). | **Sim.** A fala de prova queimada (`m05.ensaio.burn`) continua única; é menor (MENOR 2). |
| **M6.** Tarefas repetidas em toda noite (energia, disjuntor, fogo; batidas no mesmo minuto) | `data/anomalies.json` e os `power.json` não mudaram. O aviso do painel quente agora diz "nos próximos minutos", o que é mais justo. | **Não.** |
| **MENOR 1.** Repositório local fora de sincronia | Continua: a pasta local tem dezenas de arquivos modificados e o HEAD local não é o `origin`. | **Não** (processo; risco de desfazer correções num commit). |
| **MENOR 2.** `DEAD_AIR.md` com "4–6 h" e macOS | Agora "3 a 4 horas" e "Sem depot de macOS por enquanto". | **Sim.** |
| **MENOR 3.** O rádio só falava do limite dos cortes | `radio.hold_weak` agora diz "uma transmissão só se sustenta com 2 ou menos"; `radio.hold_strong` fala dos dois limites. | **Sim.** |
| **MENOR 4.** Outra Hellem na CAM-01 sem alerta no banco de câmeras | `bridge_east.gd` não mudou. | **Não.** |
| **MENOR 5.** Conquistas em `STEAM.md` falam em "1ª noite"; o jogo diz "Dia N" | Não mudou (`STEAM.md` linhas 47–59). A linha 12 também diz "Noite 3 · 03:12", mas a presença usa "Dia %d". | **Não.** |
| **MENOR 6.** `nudge_e2_2` aponta para a confissão que a Hellem recusou | `data/nudges/m05.json`: o grupo `e2` não tem condição de confiança nem `carry.confessed`. | **Não.** |
| **Rádio portátil sem ensino** (R3 mecânicas) | `walkie.teach`, 20 s depois de a Hellem estar na estação, uma vez só (`station.gd:2134`). | **Sim.** |
| **Errar depois dos cortes não custava nada** | Agora custa, até o teto de 3 (`simulation.gd:_counter`). Assim o Silêncio conquistado não se perde, e chutar todos os cartões deixa de ser de graça. | **Sim.** Bom equilíbrio. |

---

## 2. A curva das 5 noites, reavaliada

Nesta rodada só a noite 5 mudou. A curva continua: noite 1 boa, **noite 2 o trecho mais arriscado**, noite 3 a melhor, noite 4 um respiro de habilidade, noite 5 o debate.

| Noite | O que mudou | Risco agora |
|---|---|---|
| 1 | Objetivo sem o nome da Hellem. | **Baixo.** A primeira cena ficou intacta. |
| 2 | Nada. | **Médio.** Caminho único, a escolha não pesa na própria noite, e as cargas fantasmas mandam o jogador à sala de energia a cada desarme. Cai dentro das 2 h de reembolso. |
| 3 | Nada. | **Baixo.** |
| 4 | Nada (a fita da noite 4 volta mesmo com a Hellem dormindo, correção da R3 de mecânicas). | **Baixo-médio.** As batidas na parede caem no mesmo minuto das noites 2 e 3. |
| 5 | Falas de erro próprias; o fim não fica preso numa afirmação sem prova; o rádio explica os dois limites; errar depois dos cortes custa. | **Médio, por causa do A1.** No resto, o clímax ficou mais variado e mais justo. A abertura de seis falas e os cortes de ir e vir (robô até o laboratório, a S-49) continuam; aceitável. |

**Repetição na semana:** a parte de **fala** melhorou (dodge por afirmação). A parte de **tarefa** não mudou: energia → disjuntor → fogo → extintor em todas as noites, e as anomalias seguem o mesmo molde (batida no 4º minuto nas noites 2, 3 e 4; cadeira virada nas noites 2 e 4). Não é bloqueador: é textura, e quem chega à noite 4 já comprou o jogo. Mesmo assim, é a crítica mais provável nas resenhas ("repetitivo").

---

## 3. O que ainda falta do lado do programador

### ALTO

**A1. O relógio corre enquanto a Hellem manda o jogador buscar a única prova da E3 (buraco na correção do G2).**
- **Onde:** `scripts/sim/simulation.gd`, `answerable_claims()`: só conta uma afirmação como "respondível" se a prova estiver **já descoberta** (`signals.is_discovered`). `data/missions/m05/mission.json`: `idle_when` só pede os três cortes, o Teo atendido e `claims.answerable <= 0`.
- **O caso:**
  - a E3 aceita `C3` (gaveta guardada no dia 5) ou `F2` (a gaveta 214 aberta **nesta noite**, `cabinet_signal: "F2"`);
  - quem não guardou a gaveta e ainda não abriu o arquivo tem a E3 aberta e "sem prova";
  - depois dos três cortes, a noite fica "ociosa" e o `ClockPacer` acelera até 200× a partir de 3 s sem ação;
  - a fala `m05.mara.nudge_e3_2` ("Aquela gaveta do arquivo de aço...") é um "beat", e 3 s depois o relógio volta a correr **enquanto o jogador anda até o arquivo**;
  - depois da E5, o próximo "beat" é o Eco: ele chega em segundos, e o final sai `decided.held` justamente para quem estava fazendo a coisa certa.
- **Quem sofre:** o jogador com o domínio em 4 ou 5 depois dos cortes, que precisa daquela prova para o Silêncio. É o caso que o rádio (`radio.hold_weak`) manda ele resolver.
- **Correção mínima:** em `answerable_claims()`, contar também a prova que **ainda dá para achar nesta noite**: o `cabinet_signal` ainda não descoberto (a gaveta existe na estação), e, se quiser generalizar, uma lista `"findable_tonight"` em `mission.json`. Um teste: E3 aberta, F2 não descoberto, cortes feitos → `ClockPacer.idle()` falso.

**A2. A noite 5 ainda não foi percorrida de ponta a ponta nos quatro caminhos (G1 da R3c).**
- **Onde:** `docs/PLAYTEST_03.md` (sem a noite 5); `tests/scenarios/test_m05_dead_air.gd` testa as peças, não a noite inteira de uma campanha fraca.
- **Correção:** rodada headless com `dev/human_play.gd` ou `dev/dead_time_nights.gd`, registrada no `PLAYTEST_03`:
  1. Silêncio com 2 vitórias;
  2. cortes com o domínio em 5 ("held");
  3. No Ar;
  4. campanha fraca (a Hellem fora, nenhuma peça guardada, o Teo perdido);
  5. **novo:** cortes cedo com a E3 aberta e a gaveta por abrir (o A1).
- Jogar pela tela continua sendo do Allan; isto é a parte de máquina.

### MÉDIO

**A3. As screenshots da loja são de 13/10 e não vendem o jogo certo.**
- **Onde:** `dev/out/store/shot_*.png` e `shots_sheet.png`. `STEAM.md` pede `screenshot_*.png` 1920×1080 (mínimo 5), e esses arquivos não existem.
- **Problemas:**
  - nenhuma mostra o **Quadro de Sinais** ("NÃO BATE:"), a linha do tempo ou o debate com o ENSAIO, que são o diferencial;
  - a interface aparece em português, e a página principal é em inglês;
  - a do rádio no escuro com a lanterna é a imagem mais "FNAF" do conjunto;
  - são anteriores ao fogo, ao extintor e às correções de visual das rodadas 1 a 3.
- **Correção:** novo conjunto com a interface em inglês: o quadro com um conflito aceso, a CAM-04 em duas versões, o debate no rádio (domínio na tela), a Hellem na estação, o robô na Linha K e o fogo no painel. A escolha final é do Allan.

**A4. A última "voz masculina".**
- **Onde:** `ui.csv:468`, `tapes.k_loop_meta`: "voz: não identificada (masculina)" / "(male)".
- **Correção:** "voz: não identificada", como nas outras quatro chaves já corrigidas.

**A5. O rascunho da página em `STEAM.md` está velho.**
- **Onde:** `docs/STEAM.md`:
  - linha 64: "com a silhueta na porta" (a capa mudou);
  - linha 88: "Você não sai da sala" e "a voz que responde no rádio é a sua" (entrega a virada; e o jogador sai da sala);
  - linha 144: tags "Simulation" e "Free to Play";
  - linhas 47–59: "1ª noite" etc.; linha 12: "Noite 3 · 03:12".
- **Correção:** pôr a proposta da `R3b_design.md` §3 no arquivo como **rascunho**, com "3 a 4 horas" e os idiomas (EN: interface e legendas; áudio em PT). Escrever é do programador; aprovar, do Allan.

**A6. Noite 2 sem escolha que pese na noite** (M2 da R3c, sem mudança).
- **Onde:** `data/missions/m02/events.json`.
- **Correção:** isolar apaga a CAM-03 pelo resto da noite; cortar faz o ENSAIO dizer uma vez "...ainda não" no alto-falante.

**A7. Tarefas e sustos no mesmo molde em toda noite** (M6 da R3c, sem mudança).
- **Onde:** `data/anomalies.json` e os `power.json`.
- **Correção:** trocar a batida da noite 4 por outra anomalia e soltar a hora; 1 U a mais nas noites 4 e 5, ou deixar os comandos de campo desligarem cargas.

### MENOR

1. **`nudge_e2_2` aponta para a confissão recusada** (`data/nudges/m05.json`, grupo `e2`): acrescentar `{"trust_gte": 60}` ou `carry.confessed`.
2. **Uma fala só para prova queimada** (`m05.ensaio.burn`): repete quando o jogador insiste em provas que vieram pela Linha K. Uma `burn_line` por afirmação, ou duas variações alternadas.
3. **Outra Hellem sem alerta** quando a CAM-01 está desligada (`scripts/city/bridge_east.gd`).
4. **Repositório local fora do `origin`**: alinhar antes de qualquer commit desta máquina.

---

## 4. O que está forte (não mexer)

- **As falas de erro do ENSAIO por afirmação.** Respondem ao assunto ("Papel não tem pulso.", "Às 23:47 a mão dela estava na chave."), e o clímax deixou de soar como um disco arranhado.
- **Errar depois dos cortes custa, com teto em 3.** O chute deixa de ser de graça, e o Silêncio conquistado não se perde.
- **O cartão do fim** diz o que faltou, em que dia e como guardar, e explica o "held" (`end.operador.other.held`). O jogador não precisa de guia.
- **A capa sem figura.** Mais honesta com o que o jogo é.
- **O rádio que explica os dois limites do domínio.**

---

## 5. Depende do Allan (não conta contra o veredito)

- Jogar a campanha de 1 a 5 pelo menu e ouvir as falas novas (as 5 `dodge_E*` e o clímax).
- Aprovar o texto da página, a capa, as screenshots e o preço (recomendo US$ 7,99, ou grátis se o objetivo for portfólio).
- Decidir o botão "Repetir o Dia N" no fim da noite 5.
- Steamworks, App ID, conquistas, questionários de IA e de classificação, termo da atriz e publicação.

---

## Veredito

- O jogo está muito perto. Das três coisas que eu disse que faltavam na R3c, uma está feita (a capa), uma está feita com um buraco (G2 → A1), e uma não foi feita (G1 → A2).
- **O A1 é pequeno no código, mas cai no pior lugar:** o jogo manda o jogador buscar a prova (a fala da Hellem e o rádio dizendo "fraco demais") e, ao mesmo tempo, acelera o relógio até o Eco enquanto ele anda. É o tipo de injustiça que vira resenha negativa no clímax.
- **Para virar SIM, o programador precisa de:** A1 corrigido com teste; A2 rodado e registrado; A3 (screenshots em inglês com o quadro e o debate) e A4 (uma chave de texto). A5 a A7 melhoram a página e a curva, mas não seguram o lançamento.

PRONTO PARA LOJA: NÃO

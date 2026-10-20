# Revisão 2b: mecânicas e bugs (2ª rodada)

_Revisor de mecânicas, 17/10/2026, branch `audio-realista` com as mudanças ainda sem commit. Só leitura: nenhum arquivo do jogo foi alterado. Os scripts de prova estão em `/private/tmp/claude-501/r2mec/`._

## Como foi verificado

- **Simulação sem tela.** Os cenários rodaram dentro do jogo, com os autoloads carregados, por meio de uma cena externa:

  ```
  $GODOT --headless --path . /private/tmp/claude-501/r2mec/runner.tscn -- /private/tmp/claude-501/r2mec/<cenário>.gd
  ```

  | Cenário | O que testa |
  |---|---|
  | `t_m05.gd` | Noite 5: "esperar o Eco" e o relatório |
  | `m05a.gd` | Noite 5: debate, cortes e esquiva (roda com `--script`) |
  | `t_fire.gd` | Fogo × Hellem, religador, Linha K e tarefas |
  | `t_sleep.gd` | Hellem dormindo |
  | `t_walkie.gd` | Rádio portátil |
  | `t_save.gd` | Salvar no meio do debate e refazer save antigo |
  | `t_retie.gd` | Religar a Linha K depois do corte |
  | `t_ext.gd` | Mira do extintor na estação real (95 posições) |
  | `t_drop.gd` | Largar o extintor encostado na parede |

- **Testes GUT:** o resultado da suíte inteira está no fim do relatório.
- **Legenda de gravidade:**
  - **BLOQUEADOR:** trava ou estraga a campanha.
  - **GRAVE:** o jogador é punido ou enganado sem culpa, ou um sistema anula outro numa hora de história.
  - **MÉDIO:** incoerência ou confusão que um jogador atento nota.
  - **MENOR:** acabamento.

---

## 1. O que a rodada anterior pediu e o que foi feito

| Item da R2 | Situação | Prova |
|---|---|---|
| Fogo só por sobrecarga do jogador (fantasma, ENSAIO, blecaute não contam) | **Corrigido em parte.** A fantasma e os `trip_breaker` não aquecem mais. **A soltura do B pela Hellem e o religador ainda aquecem** (veja G4). | `t_fire.gd` 1 e 2 |
| O fogo não desliga o gerador nem dispara a armadilha da noite 2 | Corrigido. O espalhamento só suja o ar. | `test_panel_fire` e leitura do código |
| A Hellem não rearma o painel em chamas | Corrigido no efeito. **Mas ela ainda aceita a tarefa e diz "Disjuntor rearmado. Voltou a luz."** (veja M1) | `t_fire.gd` 4 |
| O extintor não apaga através da parede (linha de visão) | Corrigido. Das 95 posições a até 3,2 m, todas as 55 da sala apagam. As 36 bloqueadas ficam do outro lado da parede x = −11,1. As 4 bloqueadas pelo próprio console ficam de lado. | `t_ext.gd` |
| [E] com o extintor não usa consoles nem a alavanca (`held_tool`) | Corrigido. Sem prompt e sem `use`, e não dá para entrar em console com ele. | `player.gd:179`, `player.gd:460` |
| Pegar o extintor apaga a lanterna; [F] avisa "mãos ocupadas" | Corrigido. | `extinguisher.gd:129`, `player.gd:183` |
| O carregador só carrega com energia, e a lanterna aparece no berço | Corrigido. Resta um detalhe visual (MENOR 2). | `mind_effects.gd:102`, `torch_charger.gd:22` |
| Alucinações: fim de noite e epílogo, nunca na luz, longe da Hellem | Corrigido. Resta o que está em MENOR 3. | `mind_effects.gd:141`, `:179`, `:197` |
| Sons imaginários diferentes das pistas reais | Corrigido (sussurro e respiração). | `mind_effects.gd:160-171` |
| A Hellem presa na alavanca | Corrigido. "Religar o B" aparece com `at_lever`. | `radio_console.gd:1057` |
| A tarefa pausa com a Hellem dormindo | Corrigido, **mas criou o bug G3** (ela "dorme" dentro da Linha K). | `t_sleep.gd` B |
| Rádio portátil fora do direcional | Corrigido (`JOY_BUTTON_BACK`). | `input_setup.gd:25` |
| Ambiente mudo depois das batidas | Corrigido (`_exit_tree`). Resta o que está em MENOR 4. | `anomalies.gd:103` |
| Extintores falsos | Removidos. | `grep` sem resultados |
| A Hellem atravessando a grade; placa "ninguém desce" | Corrigido (aparece em 10,35; 6,25). | `mara_arrival.gd:115` |
| Relógio parado no epílogo da noite 5 | Corrigido. O relógio parado foi para a noite 3. | `anomalies.json` |
| Save: `SAVE_VERSION` 3 e `save_shape.json` | Corrigido. O formato tem `fire.*` e `mind.*`. **Refazer um save antigo acende o fogo à toa** (veja M4). | `t_save.gd` |
| Níveis de dica 0/1/2 | Funcionam: 0 desliga as falas, 1 deixa só a primeira, 2 mostra a lista de passos. | `nudges.gd:131-136`, `objective_hint.gd:160-172` |
| Falar pessoalmente (9 m, com linha de visão) | Funciona. | `hellem_talk.gd:22-45` |

---

## 2. Problemas encontrados

### GRAVE

#### G1. Noite 5: "ESPERAR O ECO (nada mais a decidir)" aparece com o debate ainda aberto e passa por ele a 45×

- **O que acontece:** o `settled_when` da noite 5 olha só os três cortes e `ensaio.hold <= 3`, ou a transmissão. Ele não olha se há afirmações abertas ou ainda por vir.
  - Com as afirmações chegando antes da hora, ganhar E1 e E2 abre E3 na hora. O rádio então oferece "Esperar o Eco (nada mais a decidir)" (`radio_console.gd:1034`).
  - Com `wait_for_eco`, o `Sim.pace()` devolve 45× sempre que `ClockPacer.idle()` é falso (`scripts/autoload/sim.gd:144-148`). E ele é falso justamente porque há uma afirmação aberta e o disjuntor está desarmado pelos cortes. A regra que impede a pressa (afirmação aberta, disjuntor caído) faz o contrário: libera a pressa máxima.
- **Como reproduzir:** `t_m05.gd`. Com a campanha FULL, às 02:51 ganhar E1 (C1) e E2 (C5), cortar K, o riser e o laboratório, e ligar `Sim.wait_for_eco = true`.
- **Evidência:**

  ```
  settled=true open=["E3"] t=02:51 breaker=false
  wait_for_eco: real seconds to eco=53.5 max pace=45.0 claims opened at real s={ "E3": 0.03, "E4": 28.9, "E5": 38.9 } open at eco=["E3","E4","E5"] hold=3
  ```

  Uma hora e vinte minutos de jogo passam em 53 s reais. E3, E4 e E5 abrem e somem sem que o jogador consiga responder.
- **Por que importa:**
  - O final escondido (`send_d1` exige `ensaio.hold <= 0`) fica impossível, e o rádio afirma que "nada mais" muda o final.
  - O mesmo vale para a transmissão: `settled_when` aceita `broadcast.on` com hold 5. Nesse caso o "Esperar o Eco" leva direto ao `eco_strike` e ao final "operador", quando ainda dava para ganhar afirmações e chegar a "no ar".
- **Correção:**
  - O `settled_when` e o `idle_when` da noite 5 passam a exigir "nenhuma afirmação aberta" e `event.claim_E5`. Para a transmissão, exigir `ensaio.hold <= 2`.
  - Em `Sim.pace()`, com `skip_to_eco`, devolver 1× (ou a pressa do `ClockPacer`) quando `open_claims()` não estiver vazio.

#### G2. A Hellem dormindo continua falando, e até confessa

- **O que acontece:** `_say()` (`simulation.gd:658-660`) não confere o sono. Todas as falas `mara_say` dos eventos saem com ela "asleep".
- **Como reproduzir:** `t_sleep.gd` A. Na noite 5, desligar a ventilação às 02:40. O ar fica ruim às 02:55 e ela dorme às ~03:05.
- **Evidência:**

  ```
  m05.mara.confess@03:06(asleep), m05.mara.not_me@03:25(asleep), m05.mara.last@04:06(asleep); F6=true
  ```

  A confissão (a prova F6) chega com ela dormindo.
- **Por que importa:**
  - Na noite 5, desligar a ventilação (2 U) é o jeito natural de abrir espaço para o amplificador (6 U).
  - O status do rádio diz "Hellem: dormindo", mas ela fala as cenas mais importantes da campanha. O mesmo vale para `mara_say` em qualquer noite com CO2.
- **Correção:**
  - `_say` com ela dormindo não emite (ou emite um ronco).
  - Eventos de história com `mara_say` ganham `"when": {"not": {"mara_condition": "asleep"}}` ou ficam para quando ela acordar. Para a confissão, um evento por condição em vez de horário fixo.

#### G3. A Hellem "dorme" dentro da Linha K por causa do ar da estação e fica perdida no Eco

- **O que acontece:** a correção da R2 (`_update_task` pausa com ela dormindo, `simulation.gd:852`) usa `mara_condition()`, que lê o CO2 **da estação** (`simulation.gd:774-781`). Na tarefa `descend_k` (25 min dentro da Linha K) ela não está na estação. Mesmo assim, a tarefa congela quando o ar da sala de controle piora. Às 04:12, o evento `eco` vê `mara_task: descend_k` e marca `hellem.lost_k`, tirando-a da estação.
- **Como reproduzir:** `t_sleep.gd` B e C. Na noite 5, com `robot.lost`, `k49.open` e confiança 80, pedir `descend_k` às 02:45 e desligar a ventilação.
- **Evidência:**
  - Com a ventilação desligada:

    ```
    B at Eco: task={ "id": "descend_k", "left": 1.0 } lost_k=true cut.lab=<null>
    ```

  - Com a ventilação ligada:

    ```
    C control (vent on): lost_k=<null> cut.lab=true
    ```

  - Perda permanente por um motivo que não existe no mundo.
- **Correção:** tarefas feitas fora da estação (`descend_k` e, se for o caso, `cut_k49`) não pausam nem dobram de tempo com o CO2. Por exemplo, um campo `"away": true` na tarefa, conferido em `_update_task` e em `_start_task`.

#### G4. A Hellem soltando o B, e o religador, ainda aquecem o painel: fogo depois de um único desarme do jogador

- **O que acontece:**
  - Quando a força da Hellem acaba, `_update_hold` fecha o B com `power.set_feeder(f, true, true)` (`simulation.gd:841`). O mesmo acontece com o religador automático (`power_grid.gd:222`).
  - Nenhum dos dois marca `external_trip`, então o desarme conta como do jogador (`panel_fire.gd:40`).
  - Enquanto o B está aberto, o painel mostra 4 unidades livres. O jogador as usa, e quando ela solta, o disjuntor desarma e esquenta os contatos em 0,55. Um único desarme do jogador nos 30 s seguintes acende o fogo.
- **Como reproduzir:** `t_fire.gd` 1. Na noite 2, `feeder_hold B 20`, depois ligar o gravador de fita e o carregador do robô, e esperar 21 s.
- **Evidência:**

  ```
  1 B open: demand=8 free=4 / 1 loads on: demand=10 breaker=true
  1 after release: breaker=false heat=0.55 lines=["m02.mara.let_go"]
  1 reset → player trips once: burning=true heat=1.05
  2 recloser closes B: breaker=false heat=0.55
  ```

- **Por que importa:** é exatamente o item 7 da R2. Na noite 2, o enigma do K8 pede segurar o B várias vezes ("me diz quando tentar de novo"). O jogador é punido por algo que a Hellem fez.
- **Correção:**
  - Marcar `power.external_trip = true` em volta do `set_feeder` da soltura e do religador.
  - Ou fazer a Hellem avisar e não soltar enquanto a carga do A passar da capacidade.
  - Ou mostrar no painel "livre enquanto o B estiver aberto".

#### G5. Rádio portátil [V] depois que a Hellem foi embora: mostra tarefas, diz que ela está "perto da mesa do mapa, esperando" e o botão não faz nada

- **O que acontece:**
  - Na noite 4, quando a Hellem sai (`m04/events.json:21`, `mara.in_station = false`), o `HellemTalk` continua ativo.
  - O [V] abre a lista com `radio._available_tasks()`, que não confere `mara.in_station` (`radio_console.gd:1047-1067`).
  - O status vem de `_mara_status()`, que cai no "pronta" (`radio_console.gd:1085`).
  - A tarefa volta `mara_absent` em silêncio (`hellem_talk.gd:96-99`).
  - Na noite 5, com `hellem.left`, o `HellemTalk` nem é criado (`station.gd:773-780`), e o [V] simplesmente não faz nada, sem som nem aviso.
- **Como reproduzir:** `t_walkie.gd`.

  ```
  hellem.left=true in_station=false
  cut_k49 available(list shows)=true
  ask cut_k49 -> { "ok": false, "reason": "mara_absent" } lines=[]
  ```

- **Por que importa:** é o momento de maior peso da campanha (ela foi embora), e o rádio afirma que ela está na sala.
- **Correção:**
  - Com `mara.in_station` falso, o [V] mostra só "Rádio portátil: sem resposta" (ou chiado), sem tarefas.
  - `_mara_status()` ganha o caso "fora da estação".
  - A noite 5 sem a Hellem dá o mesmo retorno.

### MÉDIO

#### M1. A Hellem diz "Disjuntor rearmado. Voltou a luz." quando não rearmou

- **O que acontece:**
  - A tarefa `reset_breaker` continua no menu com o painel em chamas: `radio_console.gd:1060` só olha `breaker_ok`.
  - O efeito não rearma (`simulation.gd:617`), mas a `done_line` sai sempre (`simulation.gd:860-861`).
  - O mesmo acontece durante o bloqueio de 300 s da armadilha do gerador, e com a carga acima da capacidade.
- **Evidência (`t_fire.gd` 4 e 5):**

  ```
  4 after errand: breaker_ok=false burning=true lines=["m02.mara.on_it","m02.mara.breaker"]
  5 after errand: breaker_ok=false lockout=254 lines=[... "m02.mara.breaker"]
  ```

- **Correção:**
  - Esconder ou desabilitar a tarefa enquanto `fire.burning()`.
  - O efeito devolver o resultado, e a tarefa escolher a fala certa: rearmou, "está pegando fogo" ou "não vai, ainda está travado".

#### M2. Noite 5: o ENSAIO "morre" e depois volta

- **O que acontece:**
  1. Com hold 3 e os três cortes, `all_cut` dispara (`m05/events.json:672`): "...está muito silencioso aqui dentro." e `ensaio_dying`.
  2. Logo depois, E3 abre antes da hora.
  3. Uma esquiva (prova limpa, mas errada) sobe o hold para 4 (`simulation.gd:1161`).
  4. O `settled_when` volta a ser falso, e o final vira "operador/held" ("ele voltou por cada corte"), depois de o jogo ter dito que ele estava morrendo.
- **Evidência (`m05a.gd`):**

  ```
  A settled=true ... dying=true
  A E3 F5 -> dodged hold=4
  A after dodge settled=false
  ```

- **Correção:** depois de `all_cut`, esquivas não sobem o hold (ou ficam limitadas a 3). Ou a fala de "morrendo" só sai no fim da noite.

#### M3. Religar a Linha K depois de cortar deixa o estado incoerente

- **Na noite 5:** `k.cut.station` é uma flag que nunca volta. Religar K pelo painel (`power_console.gd:182`, sem bloqueio) mantém o final "silêncio real" com K no barramento. A F3 também continua contando como "limpa".
  - Evidência (`t_retie.gd`): `k_on_bus=true k.cut.station=true outcome=silencio_real`.
- **Na noite 2:** religar K com a demanda acima da capacidade não desarma (`simulation.gd:298-301` não confere a demanda). Isso dá um estado impossível de 13/12 com o disjuntor ligado.
  - Evidência (`t_fire.gd` 3): `K re-tied: demand=13 cap=12 breaker_ok=true`.
- **Correção:**
  - Depois do corte, a chave K fica travada (o cabo foi cortado).
  - `power.k_tie` com `on=true` faz o mesmo teste de `set_phantom`, como desarme do jogador.

#### M4. Refazer um save de outra versão acende o fogo do painel à toa

- **O que acontece:** `Sim.replay_state` refaz só as intenções com `sim.advance`. O resfriamento dos contatos acontece em `fire.update`, chamado só pela estação em tempo real (`station.gd:2112-2114`). No replay, dois desarmes com 10 minutos de diferença somam 1,1 de calor.
- **Evidência (`t_save.gd`):**

  ```
  live play: burning=false heat=0.55
  replayed (older save version): burning=true heat=1.1
  ```

  O medo e a bateria também não são refeitos.
- **Por que importa:** hoje só afeta os saves antigos do Allan. Mas é o caminho de todo save de jogador no primeiro patch que subir o `SAVE_VERSION`.
- **Correção:** esfriar o painel também em `Simulation.advance` (tempo de jogo dividido por `clock.scale`), ou gravar o calor no log a cada desarme e restaurar `fire`/`mind` do save antigo quando o formato dele permitir.

#### M5. O fogo chega sem nenhum aviso

- **O que acontece:**
  - Com `TRIP_HEAT 0,55` e `COOL 1/300` em segundos **reais**, a regra real é "dois desarmes do jogador em menos de 30 s reais".
  - O comentário diz "~2 min" (`panel_fire.gd:18`).
  - O bloqueio de 30 s é em tempo de jogo, ou seja, 15 s reais, e 3,75 s com a Hellem andando (4×).
  - Depois do primeiro desarme não há aviso nenhum ("os contatos estão quentes", cheiro, estalo). `grep` por `heat` em `scripts/station`: nada.
- **Por que importa:** na noite 1 (tutorial), ligar a bomba sem tirar carga desarma. Repetir o erro uma vez acende o painel, e a mensagem só explica depois.
- **Correção:** um aviso no primeiro desarme (nota, som de estalo, fumacinha) e o comentário corrigido. Avaliar o esfriamento em tempo de jogo, coerente com o bloqueio.

#### M6. Com o extintor na mão, nada diz como espirrar ou largar

- **O que acontece:**
  - O prompt some ("hands full: no prompts", `player.gd:460`).
  - A mensagem "O fogo apagou. O painel pode ser religado." leva o jogador a apertar [E] na alavanca, e ele espirra de novo.
  - Só o [Q] (ou B no controle) larga o extintor, e isso não é dito em lugar nenhum.
- **Correção:** com o extintor na mão, mostrar `{interact} segurar: espirrar · {focus_exit} largar`, e repetir o "largar" no `fire.out`.

#### M7. Um `Interactable` desligado continua bloqueando a mira

- **O que acontece:** `Player.hover_along` (`player.gd:471-480`) para no primeiro `Interactable`, mesmo desligado. A caixa "Falar com a Hellem" (0,7 × 1,7 × 0,7 m, `hellem_talk.gd:57`) está presa nela e fica desligada quando ela está ocupada ou dormindo.
  - Com ela no painel (segurando o B ou rearmando), a caixa tapa a alavanca. É o resto do item 5 da R2.
- **Correção:** um `Interactable` desligado tira a camada (`collision_layer = 0`), ou `hover_along` passa a ignorá-lo e seguir o raio.

#### M8. O relatório do final "held" sugere o que o jogador acabou de fazer

- **O que acontece:**
  - "Você cortou a Linha K nos três pontos, mas o ENSAIO ainda tinha domínio demais..." vem seguido de "Havia outro jeito: Três saídas: cortar a Linha K nos três pontos...".
  - A causa é que `end.operador.other.held` não existe (`ui.csv:1029-1030`).
- **Evidência:** saída do `t_m05.gd` (relatório completo impresso).
- **Correção:** criar `end.operador.other.held` em PT e EN, por exemplo "Antes de cortar, derrube o que ele afirma: com o domínio dele em 3 ou menos, os cortes o calam".

#### M9. O [V] não é ensinado em lugar nenhum

- **O que acontece:**
  - `InputHints.format` não troca `{walkie}` (`input_hints.gd:51`).
  - Nenhum texto de objetivo, dica ou manual cita o rádio portátil.
  - Só aparece na lista de controles dos ajustes.
- **Correção:** acrescentar `walkie` ao `format` e uma linha na primeira noite com a Hellem na estação (noite 2): "{walkie} chama a Hellem de qualquer lugar".

#### M10. Os sistemas revisados continuam fora do git

- **O que acontece:** `git status` mostra estes arquivos como não rastreados (`??`):
  - `scripts/sim/panel_fire.gd`, `scripts/sim/player_mind.gd`;
  - `scripts/station/{hellem_talk,mind_effects,anomalies,panel_fire_view,drip_spot}.gd`;
  - `data/anomalies.json`;
  - `assets/audio/` inteira.
- **Também soltos:** `scripts/station/*.orig` e `dev/_tmp_*`.
- **Por que importa:** um clone ou uma build feita do `main` não teria nada disso.
- **Correção:** commitar, apagar os `.orig` e `_tmp_`.

### MENOR

1. **O extintor atrapalha o rádio portátil:**
   - com o menu do [V] aberto, clicar num botão (ou apertar A) também espirra, porque `extinguisher.gd:242` lê `Input` direto e não sabe do menu;
   - fechar o menu com B no controle (`ui_cancel`) também é `focus_exit` e larga o extintor no mesmo quadro (`extinguisher.gd:237`).
2. **Carregador sem energia:** a lâmpada vermelha acende e o texto diz "carregando N%" mesmo sem energia (`torch_charger.gd:44-46`, `mind_effects.gd:126`). A bateria não sobe, mas nada avisa.
3. **Medo e alucinações:**
   - sentar em qualquer console zera o medo, porque `in_dark() and console == null` conta como luz (`mind_effects.gd:102`);
   - as alucinações não param durante legendas, momentos ao vivo (`live_when`) nem os desarmes de história da noite 5 (`mind_effects.gd:141`);
   - "Reduzir efeitos" mantém o véu escurecendo e o coração.
4. **Batidas (anomalias):**
   - os timers das batidas usam `create_timer` padrão e tocam com o jogo pausado (`anomalies.gd:97`);
   - o `_exit_tree` sempre devolve o volume antigo do barramento Ambience, desfazendo um ajuste feito depois (`anomalies.gd:103-107`, a condição é redundante);
   - as batidas recomeçam a cada carregamento (`_t` não é salvo);
   - a posição "atrás da parede" não testa se existe parede;
   - na noite 3, o relógio parado é o da sala do rádio, o que o jogador usa para ler a hora.
5. **"A fumaça está tomando a estação" na noite 1:** na noite 1 (sem medidor `co2`), o espalhamento não faz nada além dessa nota, que então é falsa (`simulation.gd:82-84`).
6. **`_start_task` tira a Hellem da alavanca cedo demais:** limpa `mara.at_lever` antes de conferir sono e recusa (`simulation.gd:797-800`). Um pedido recusado tira a Hellem da alavanca.
7. **A segura do B ignora o sono e o disjuntor:**
   - `_update_hold` continua contando a segura com ela dormindo;
   - `k.pulse_with_b_open` é gravado mesmo com o disjuntor desarmado (CAM-03 apagada). É o resto do item 6 da R2.
8. **Largar o extintor dentro da parede:** encostado na parede, ele cai a 0,5 m à frente sem teste de colisão. Em `t_drop.gd` ele ficou em x = −11,10, metade dentro da parede (ainda dá para pegar; numa divisória fina, passaria para o outro lado). Fica em `extinguisher.gd:220`.
9. **O hold vira número quebrado no save:** `ensaio.hold` volta do save como `4.0` (float), por causa do JSON. As regras funcionam, mas o `result_flags.hold` da campanha passa a ser float.
10. **O [V] durante o epílogo ou o fim da noite** abre o menu e falha calado (`reason: "ended"`).

---

## 3. Noite 5, os pontos pedidos

- **O `ClockPacer` acelera algo errado?** Sozinho, não: o `idle_when` exige "nenhuma afirmação aberta", e o `test_clock_pacer` cobre isso. **O problema é o "Esperar o Eco", que ignora o `idle`** (G1).
- **Afirmações antes da hora:** funcionam (`test_the_next_claim_comes_once_the_last_is_answered`). Salvar e carregar entre "E1 vencida" e "E2 aberta" mantém tudo: `after load: E2 orig=open loaded=open hold=4/4.0`.
- **Jogador preso sem caminho:**
  - Nenhum travamento: a noite sempre termina no Eco.
  - Numa campanha pobre (Hellem fora, Teo perdido, sem recados), só E3 (F2) e E5 (F3, depois do corte da estação) podem ser vencidas. Basta **uma** esquiva para o "Silêncio" ficar impossível, e nada avisa. É decisão de design, mas vale uma dica ("ele ganha terreno quando você erra").
- **Relatório "held":** escolhido certo. O "outro jeito" contradiz (M8).

---

## 4. Testes GUT

- `tools/run_tests.sh` passou inteiro: **566 de 566 testes**, 18 126 asserts, código de saída 0, em 457 s.
- Nenhum teste cobre G1 a G5 nem M1 a M4. Cada um precisa de um teste de cenário, nos moldes dos scripts deste relatório.
- `test_panel_fire.gd:5-12` ainda põe `breaker_ok = true` à mão, pulando o bloqueio de 30 s.

**Por que NÃO:** há 5 problemas GRAVES.

1. Na noite 5, o rádio oferece "nada mais a decidir" e passa a 45× pelo debate (G1).
2. A Hellem dormindo confessa (G2).
3. A Hellem se perde na Linha K por causa do ar da estação (G3).
4. O fogo ainda nasce de uma ação da Hellem (G4).
5. O rádio portátil mente depois que ela vai embora (G5).

Não há bloqueador nem travamento: toda noite termina.

---

PRONTO PARA LOJA: NÃO

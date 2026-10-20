# Revisão 3: mecânicas e bugs (3ª rodada)

_Revisor de mecânicas, 17/10/2026. Só leitura: nenhum arquivo do jogo foi alterado. Os scripts de prova estão em `/private/tmp/claude-501/r3mec/`._

## Como foi verificado

- **Código revisado:** as mudanças do commit `63c368f`, que está em `origin/audio-realista`. A pasta local está noutro estado (veja G4). Nos arquivos de simulação, a pasta local e o `63c368f` são iguais: `scripts/sim`, `scripts/autoload/sim.gd` e os `events.json`/`mission.json` das noites 2 e 5.
- **Simulação sem tela:**

  ```
  $GODOT --headless --path . /private/tmp/claude-501/r3mec/runner.tscn -- /private/tmp/claude-501/r3mec/<cenário>.gd
  ```

  | Script | O que testa |
  |---|---|
  | `t_m05.gd`, `m05a.gd`, `t_sleep.gd`, `t_fire.gd`, `t_walkie.gd`, `t_retie.gd`, `t_save.gd` | Os mesmos cenários da R2b |
  | `t3_sleep.gd` | A Hellem dormindo nas noites 2, 4 e 5 |
  | `t3_wait.gd` | Salvar e carregar com eventos "waiting" |
  | `t3_tape.gd` | Noite 4: a fita chega com ela dormindo |
  | `t3_brute.gd` | Noite 5: chutar respostas depois dos cortes |
  | `t3_hz.gd` | Noite 5: domínio 0 com ela dormindo |
  | `t3_drop2.gd` e `t3_where.gd` | Largar o extintor em 448 posições da estação |

- **Suíte GUT inteira** (`tools/run_tests.sh`, na pasta local): **572 de 572 passando**, em 360 s.
- **Legenda de gravidade:**
  - **BLOQUEADOR:** trava ou estraga a campanha.
  - **GRAVE:** o jogador é punido ou enganado sem culpa, ou um sistema anula outro numa hora de história.
  - **MÉDIO:** incoerência ou confusão que um jogador atento nota.
  - **MENOR:** acabamento.

---

## 1. O que a R2b pediu e o que foi feito

| Item da R2b | Situação | Prova |
|---|---|---|
| **G1** "Esperar o Eco" com debate aberto, a 45× | **Resolvido.** Com E3 aberta, `settled=false`. Mesmo forçando `wait_for_eco`, a pressa máxima fica em 1,0. **Mas a correção criou o MÉDIO M1.** | `t_m05.gd`: `settled=false open=["E3"]`, `max pace=1.0` |
| **G2** A Hellem fala dormindo | **Resolvido em parte.** Os eventos com `mara_say` no nível de cima esperam ela acordar: a confissão da noite 5 sai às 03:15, quando ela acorda. **Os `mara_say` dentro de `if/then` continuam saindo com ela dormindo (G1 abaixo). Segurar o evento inteiro criou o BLOQUEADOR B1.** | `t_sleep.gd` A: `F6=false`, sem falas dormindo; `t3_wait.gd` |
| **G3** A Hellem "dorme" dentro da Linha K | **Resolvido.** | `t_sleep.gd` B: `lost_k=<null> cut.lab=true` com a ventilação desligada |
| **G4** A soltura do B e o religador aquecem o painel | **Resolvido.** | `t_fire.gd` 1 e 2: `heat=0.0` |
| **G5** Rádio portátil depois que ela foi embora | **Resolvido no código.** Só chiado e "Ela não está na estação", sem tarefas. Na noite 5 aparece o aviso. | `hellem_talk.gd:97-101`, `radio_console.gd:1051`, `station.gd:2276` |
| **M1** "Disjuntor rearmado" sem rearmar | **Resolvido em parte.** Agora ela diz "Não rearma". A tarefa ainda aparece com o painel em chamas (MENOR 1). | `t_fire.gd` 4 e 5: `lines=[..., "m02.mara.breaker_wont"]` |
| **M2** O ENSAIO "morre" e volta | **Resolvido**, mas a correção criou o **GRAVE G2**. | `m05a.gd`: `dodged hold=3`, sem `settled` subindo |
| **M3** Religar a K | **Resolvido.** Na noite 5, `k.cut.station` volta a falso e o final vira `operador`. Na noite 2, a K religada acima da capacidade desarma. | `t_retie.gd`; `t_fire.gd` 3: `breaker_ok=false` |
| **M4** Refazer save antigo acende fogo | **Resolvido.** O replay deu `heat=0.6` sem fogo; o jogo ao vivo deu 0,85. | `t_save.gd` |
| **M5** Fogo sem aviso | **Resolvido.** Agora há `fire.hot` no desarme, e o esfriamento é de 1/1200. Resta um ajuste (MENOR 2). | `station.gd:621`, `panel_fire.gd:18` |
| **M6** Extintor não ensina | **Resolvido em parte.** `ext.how` aparece ao pegar. O `fire.out` ainda não lembra o [Q] (MENOR 4). | `extinguisher.gd:128` |
| **M7** `Interactable` desligado bloqueia a mira | **Não resolvido** (M2 abaixo). | `player.gd:482-489` |
| **M8** Relatório "held" sugere o que o jogador fez | **Não resolvido** (M3 abaixo). | `t_m05.gd`: o relatório ainda imprime "Havia outro jeito: Três saídas: cortar a Linha K nos três pontos..." |
| **M9** O [V] não é ensinado | **Não resolvido** (M4 abaixo). | `input_hints.gd:51` sem `walkie`; nenhum texto usa `{walkie}` |
| **M10** Arquivos fora do git | **No remoto, resolvido** (`63c368f` tem tudo). **Na pasta local piorou** (G4 abaixo). | `git status` |

---

## 2. Problemas encontrados

### BLOQUEADOR

#### B1. Dormindo, a Hellem "segura" eventos inteiros, não só a fala. Na noite 4, a fita chega em casa e o jogo dá "fora de alcance"

- **O que acontece:**
  - A correção da R2b faz o `EventScheduler.collect` adiar todo evento que tenha `mara_say` enquanto ela dorme (`scripts/sim/event_scheduler.gd:27-49`). Isso inclui os efeitos de jogo que vêm junto com a fala.
  - Na noite 4, o evento `tape_home` (`data/missions/m04/events.json`, quando `robot.has_tape` e `robot_docked`) liga `lab.tape_home` e descobre L2.
  - Se ela estiver dormindo quando o robô atraca com a fita, nada disso acontece. Se não acordar até o fim, o resultado da noite cai em `fora_de_alcance`, e a fita do laboratório nunca vai para a noite 5. Ela é uma das peças do final escondido.
  - Dormir é fácil de acontecer. A noite 4 começa com 12 de 12 U, e desligar a ventilação (2 U) é o jeito natural de abrir espaço. Ela dorme cerca de 25 minutos de jogo depois, e a ventilação não religa sozinha fora da noite 1.
- **Também na noite 2:** a armadilha do gerador (`generator_trap`: −15 de confiança, apagão de 300 s) deixa de existir com ela dormindo. O jogador desliga e religa o gerador sem nenhum castigo.
- **Como reproduzir:** `t3_tape.gd`. Noite 4, ventilação desligada; às 03:40 o robô atraca com `robot.has_tape`.
- **Evidência:**

  ```
  docked with tape at 03:40: cond=asleep tape_home=<null> L2=false
  end: outcome=fora_de_alcance tape_home=<null> L2=false
  (religando a ventilação às 03:55) end: outcome=fita tape_home=true ... lines=["m04.mara.tape_home@04:10", "m04.mara.leave@04:10"]
  ```

  Gerador (`t3_sleep.gd` C):

  ```
  gen off asleep: trap=<null> lockout=0.0 breaker=true trust=55
  ... woke: trap=<null> trust=55
  ```

- **Correção:**
  - Nunca segurar o evento; segurar só a fala. Em `Simulation.run_effects`, um `mara_say` com ela dormindo vai para uma fila de falas pendentes, que sai quando ela acordar (ou é descartado, ou vira um ronco). Os outros efeitos rodam na hora.
  - Para cenas em que a fala **é** o conteúdo (a confissão F6 da noite 5), pôr a condição no dado: `"when": {"all": [..., {"not": {"mara_condition": "asleep"}}]}` sem `at`, ou com `at` mais `early`.
  - Teste: noite 4 com a ventilação desligada e o robô trazendo a fita. Esperar `outcome == "fita"`.

### GRAVE

#### G1. Falas dentro de `if/then` continuam saindo com ela dormindo: ela confessa ou vai embora da estação dormindo

- **O que acontece:** `_she_speaks` só olha o primeiro nível do `do` (`event_scheduler.gd:53-57`). Quatro eventos têm `mara_say` só dentro de `then/else`:
  - m01 `patience`;
  - m04 `battery_low`;
  - m04 `hellem_hears`;
  - m05 `hold_zero`.

  O ato `broadcast` da noite 5 também tem.
- **Como reproduzir:** `t3_sleep.gd` A (noite 4, ventilação desligada, L2 descoberta) e `t3_hz.gd` (noite 5).
- **Evidência:**

  ```
  A75 cond=asleep confessed=true ... "m04.mara.confess@03:15(asleep)"
  A40 cond=asleep left=true in_station=false ... "m04.mara.leave@03:15(asleep)"
  m05: "m05.mara.quiet@03:08(asleep)"
  ```

  Na noite 4, a confissão (H1) ou a saída dela da estação, o momento mais pesado da noite, acontece com ela dormindo.
- **Correção:** a mesma do B1. Conferir o sono no próprio `mara_say` (`simulation.gd`, efeito `mara_say` e `_say`), em vez de olhar o evento. No mínimo, tornar `_she_speaks` recursivo. O `hellem_hears` também precisa de `{"not": {"mara_condition": "asleep"}}` no `when`.

#### G2. Noite 5: depois dos três cortes, chutar respostas não custa nada, e o domínio desce a 0 na força bruta

- **O que acontece:** a correção do M2 da R2b faz a esquiva depois de `event.all_cut` não subir o domínio (`simulation.gd:1183-1185`). Com isso:
  1. o jogador ganha duas afirmações (domínio 3);
  2. corta os três pontos;
  3. testa todas as cartas em E3, E4 e E5 até acertar.

  O domínio chega a 0 sem pensar. A regra de 13/10 ("guessing cost nothing") volta a valer na metade final da noite, e o domínio 0 é a condição do final escondido (`send_d1`) e da fala `hold_zero`.
- **Como reproduzir:** `t3_brute.gd`.
- **Evidência:**

  ```
  all_cut=true hold=3
  after brute force: tries=14 dodges=10 hold=0 claims=["won","won","won"] settled=true
  control (no cuts) brute force: dodges=12 hold=4
  ```

- **Correção:** depois de `all_cut`, a esquiva ainda custa, mas com teto em 3: `hold = mini(3, hold + dodge_cost)`. O final "silêncio" fica garantido, e o 0 continua exigindo acerto.

#### G3. Largar o extintor encostado num móvel o faz sumir dentro dele. Se o painel pegar fogo depois, a estação fica sem energia até o fim da noite

- **O que acontece:**
  - `_put_down` coloca o extintor 0,5 m à frente do jogador, sem nenhum teste de colisão (`scripts/station/extinguisher.gd:259`).
  - Encostado num armário ou numa mesa, ele cai **dentro** da caixa de colisão. O raio do [E] bate na caixa antes da área do extintor.
  - Com o painel em chamas, o disjuntor não rearma (`simulation.gd:270`, `power_console.gd:218`), e o fogo não apaga sozinho (`REKINDLE_PER_S`).
  - Na noite 5, isso tira a energia do rádio e do debate.
  - A posição do extintor não é salva, então só carregar um save devolve o extintor ao suporte. O jogo não diz isso.
- **Como reproduzir:** `t3_drop2.gd` pressiona o jogador contra o que houver, nas 4 direções, a partir de uma grade da estação. Para cada largada, procura algum lugar livre a até 2 m de onde o [E] ache o extintor. `t3_where.gd` diz em que ele caiu.
- **Evidência:** 448 largadas, 6 sem nenhum lugar de onde pegar, em 3 pontos:

  ```
  (-8.0, 5.43) olhando +z -> extintor em (-8.0, 5.93): dentro de um StaticBody de 1,5 m de altura
  (5.0, 3.25)  olhando +z -> (5.0, 3.75): dentro de um tampo de 1,0 m
  (6.0, 6.0)   olhando +z -> (6.0, 6.5): dentro de um armário de 1,4 m
  ```

  A busca não confere se o lugar é alcançável a pé, então o número real é igual ou maior que esse.
- **Correção:**
  - Antes de largar, testar com um `ShapeCast` o cilindro do extintor no ponto de largada. Se bater, recuar para os pés do jogador. Se ainda bater, devolver o extintor ao suporte.
  - Também: se o extintor estiver fora do alcance quando o fogo começar, devolvê-lo ao suporte (ou pôr um segundo extintor no corredor).

#### G4. A pasta local não é o que está no remoto: um build feito daqui não teria a rodada 2 inteira

- **O que acontece:**
  - `audio-realista` local e `origin/audio-realista` divergiram: 9 commits só aqui (versões antigas, de antes do rebase, dos mesmos trabalhos) e 31 só lá, incluindo `63c368f`.
  - A pasta local **não tem**:
    - `scripts/robot/k_cable.gd`;
    - `scripts/robot/tunnel_plan.gd`;
    - `dev/robot_route.*`;
    - `tests/integration/test_k_cable_and_plan.gd`;
    - as 15 linhas finais de `test_m04_out_of_reach.gd`;
    - o `report_variants` da noite 4 (`m04/mission.json`).
  - Os sistemas da R2 (`panel_fire`, `hellem_talk`, `mind_effects`, `anomalies`, `assets/audio/` com as 580 vozes...) aparecem como não rastreados (`??`).
  - Continuam soltos: `dev/_tmp_*`, `scripts/station/*.orig`.
- **Como reproduzir:** `git status`; `git log --oneline origin/audio-realista..HEAD`; `git diff --stat 63c368f -- scripts data tests`.
- **Correção:**
  1. Antes de qualquer build, alinhar a pasta com `origin/audio-realista`. Guardar antes o que for trabalho novo: `console.gd`, `console_arms.gd` e os planos do trailer.
  2. Apagar `_tmp_` e `.orig`.
  3. Fazer o build a partir de um checkout limpo do commit aprovado.

### MÉDIO

#### M1. Noite 5: depois de "...está muito silencioso aqui dentro.", uma afirmação aberta segura a noite em tempo real (até ~36 min)

- **O que acontece:**
  - O `settled_when` e o `idle_when` agora exigem nenhuma afirmação aberta, e as afirmações nunca se fecham sozinhas.
  - O jogador que corta tudo com domínio 3 ouve o ENSAIO "morrendo" e acha que acabou, mas E3 está aberta (abre antes da hora).
  - Não aparece "Esperar o Eco", a pressa automática nunca entra e nada diz que falta responder.
  - Das ~03:00 às 04:12 são 72 minutos de jogo, ou 36 minutos reais a 2×, a menos que ele segure [T].
- **Evidência:** em `t_m05.gd`, mesmo com `wait_for_eco` forçado, passaram 600 s reais com pressa máxima 1,0 e `open=["E3"]`.
- **Correção:**
  - Com a correção do G2 (teto 3), o resultado "silêncio" fica garantido depois de `all_cut`. A partir daí, permitir o "Esperar o Eco" com o aviso "ainda há afirmações abertas: responder pode mudar o final" (ou parar a espera quando uma nova afirmação abrir).
  - E/ou uma nota no `all_cut`: "Ele ainda fala. Responda o que restar."

#### M2. (R2b M7, ainda aberto) Um `Interactable` desligado continua tapando a mira

- **Onde:** `player.gd:482-489`. `hover_along` para no primeiro `Interactable`, mesmo desligado.
- **Efeito:** a caixa "Falar com a Hellem" (0,7 × 1,7 × 0,7 m) tapa a alavanca e o painel quando ela está lá, ocupada ou dormindo.
- **Correção:** desligado, `collision_layer = 0`, ou o raio segue com `exclude`.

#### M3. (R2b M8, ainda aberto) O relatório do final "held" manda fazer o que o jogador acabou de fazer

- **Evidência (`t_m05.gd`):**

  ```
  "Você cortou a Linha K nos três pontos, mas o ENSAIO ainda tinha domínio demais..."
  "Havia outro jeito: Três saídas: cortar a Linha K nos três pontos, ..."
  ```

- **Causa:** falta `end.operador.other.held` em `data/i18n/ui.csv`.
- **Correção:** criar a chave, por exemplo "Antes de cortar, derrube o que ele afirma: com o domínio em 3 ou menos, os cortes o calam."

#### M4. (R2b M9, ainda aberto) O rádio portátil [V] não é ensinado em lugar nenhum

- **O que acontece:**
  - `InputHints.format` não conhece `{walkie}` (`scripts/autoload/input_hints.gd:51`).
  - Nenhum objetivo, dica ou manual cita o [V]. Só aparece na lista de controles.
- **Correção:** acrescentar `walkie` ao `format` e uma linha no início da noite 2.

### MENOR

1. **A tarefa "Rearmar o disjuntor" com o painel em chamas:**
   - continua no menu durante o fogo e o bloqueio da armadilha (`radio_console.gd`, `_available_tasks` só olha `breaker_ok`);
   - ela vai até o painel e diz "Não rearma". A fala está certa, mas a tarefa nem deveria ser oferecida durante o fogo.
2. **O aviso `fire.hot` diz "agora", mas o perigo dura bem mais:**
   - com 1/1200, depois de dois desarmes em 3 min o calor fica em 0,95, e qualquer desarme nos 10 min reais seguintes acende o painel;
   - três desarmes em ~13 min queimam;
   - nada mostra o calor (cheiro, estalo ou fumaça contínua).
   - **Sugestão:** "Os contatos vão levar uns minutos para esfriar", e uma fumacinha no painel enquanto `heat > 0.5`.
3. **Extintor e rádio portátil juntos:**
   - com o menu do [V] aberto, [Q] ou o botão direito larga o extintor;
   - no controle, B fecha o menu (`ui_cancel`) e larga o extintor no mesmo quadro (`extinguisher.gd:280`, sem conferir o painel).
   - O espirro pelo clique foi resolvido (`mouse_mode`).
4. **`fire.out` não lembra como largar:** "O painel pode ser religado" leva ao [E] na alavanca, que só espirra. Acrescentar "{focus_exit} largar o extintor".
5. **Sono × segura do B:**
   - `_update_hold` continua contando a segura e diz `m02.mara.let_go` com ela dormindo (`simulation.gd:850-861`);
   - `_start_task` tira a Hellem da alavanca antes de conferir sono e recusa (`simulation.gd:812-815`).
6. **Eventos em espera saem todos juntos quando ela acorda:** a condição é avaliada na hora em que ela acorda, não na hora do evento. Por exemplo, a confissão das 03:06 pode sair durante o Eco se ela acordar tarde.
7. **Replay de save antigo:**
   - `fire.spray` vira uma intenção por quadro no log (~60 por segundo);
   - no replay, `fire.update` avança o fogo aceso em segundos de jogo (o dobro dos reais). Um fogo apagado aos 50 s reais chega a 100 s no replay e espalha fumaça (CO2 1200) que não houve.
8. **Religar a K depois do `all_cut`:** o ENSAIO já disse que está morrendo (`event.all_cut` fica verdadeiro). Hoje as esquivas ficam de graça até o novo corte; com a correção do G2, isso deixa de importar.
9. **Itens da R2b sem mudança:**
   - MENOR 2: lâmpada do carregador sem energia;
   - MENOR 3: medo zera em console, efeitos durante legendas;
   - MENOR 4: batidas tocam com o jogo pausado, volume do `_exit_tree`;
   - MENOR 5: "fumaça" na noite 1 sem CO2;
   - MENOR 9: `hold` float no save.

---

## 3. Conferências sem problema

- **Salvar e carregar com eventos "waiting":** o `to_dict` grava `waiting`. Depois de carregar e religar a ventilação, a confissão sai às 03:15 com F6, igual ao jogo sem save (`t3_wait.gd`).
- **`mara_away`:** a Hellem na Linha K fala normalmente pelo rádio. A tarefa não pausa, e o Eco não a perde (`t_sleep.gd` B).
- **Religar a K na noite 2** desarma acima da capacidade, e conta como desarme do jogador (aquece o painel; coerente).
- **Chaves `.full` dos objetivos:** as 47 têm EN e PT, todas com a chave base. Nenhum `{token}` desconhecido nos textos, fora `{operator}`, que é tratado por `StoryText`.
- **Vozes em outro idioma:** caem para `pt_BR` via `ResourceLoader.exists`, o que funciona no build exportado.
- **Cartão final e presença na Steam** usam o `day` da missão.

---

## Resumo

| Gravidade | Itens |
|---|---|
| BLOQUEADOR | B1: dormindo, ela segura eventos inteiros. A fita da noite 4 vira "fora de alcance", e a armadilha do gerador some. |
| GRAVE | G1: falas aninhadas saem dormindo (confissão e saída na noite 4). G2: força bruta depois dos cortes leva o domínio a 0. G3: extintor some dentro de móveis, e o fogo fica sem solução. G4: a pasta local diverge do remoto. |
| MÉDIO | M1: afirmação aberta segura a noite 5 em tempo real. M2: `Interactable` desligado tapa a mira. M3: relatório "held". M4: [V] não ensinado. |
| MENOR | 9 itens |

PRONTO PARA LOJA: NÃO

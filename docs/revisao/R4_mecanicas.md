# Revisão 4: mecânicas e bugs (4ª rodada)

_Revisor de mecânicas, 17/10/2026. Só leitura: nenhum arquivo do jogo foi alterado. Os scripts de prova estão em `/private/tmp/claude-501/r4mec/`._

## Como foi verificado

### O que foi testado

- **Código testado:** o commit `12d9e7b` (`origin/audio-realista`).
- **A pasta local não serve para testar.** Ela não bate com o `12d9e7b`:
  - `data/missions/m04/mission.json`: falta o `report_variants`, e há uma coordenada diferente;
  - faltam `scripts/robot/k_cable.gd` e `tunnel_plan.gd`;
  - `tunnel_set.gd`, `console.gd` e `console_arms.gd` estão diferentes;
  - outra sessão estava editando estes arquivos **durante** esta revisão, sem commit: `simulation.gd` (`_still_findable`), `extinguisher.gd`, `player.gd`, `mara_actor.gd` e `panel_fire_view.gd`, além do teste novo `test_flashlight_look.gd`.
- **Cópia limpa do `12d9e7b`:** `scripts/`, `data/` e `tests/` saíram de `git cat-file --filters 12d9e7b:...` para `/private/tmp/claude-501/r4mec/tree`. `assets/`, `scenes/` e `.godot/imported` são links só de leitura (`scenes/` é igual ao commit). Todos os cenários rodaram nessa cópia:

  ```
  cd /private/tmp/claude-501/r4mec/tree
  $GODOT --headless --path . ../runner.tscn -- /private/tmp/claude-501/r4mec/<cenário>.gd
  ```

### Suíte GUT

- **Pasta local** (`tools/run_tests.sh`, antes das edições da outra sessão): **573 de 573 passando**.
- **Cópia do `12d9e7b`:** 571 de 575.
  - Dois testes falharam por falta de arquivos na cópia (`default_bus_layout.tres` e `docs/dublagem`). Depois de copiados, passaram.
  - Os outros dois são do teste novo `test_flashlight_look.gd`, que **não está no commit** (veja M4).
  - Ou seja, os 573 testes do próprio commit passam.

### Scripts novos

| Script | O que testa |
|---|---|
| `t4_held.gd` | Falas seguradas: noite 4 (`hellem_hears`), noite 5 (confissão), salvar e carregar com `mara.held`, ela nunca acordar, armadilha da noite 2 |
| `t4_burst.gd` | O que ela fala quando acorda tarde |
| `t4_dead.gd` e `t4_strong.gd` | Tempo morto da noite 5, com o `Sim._process` e o `ClockPacer` de verdade, em 6 campanhas e estilos de jogador |
| `t4_misc.gd` | Pressa com prova ainda por achar; erro depois dos cortes; sono no B |
| `t4_drop.gd` | 448 largadas do extintor encostado em móveis e paredes |
| `t4_text.gd` | Textos e vozes novas |

Também rodaram de novo os da R3 (`t3_tape`, `t3_sleep`, `t3_hz`, `t3_brute`).

### Legenda de gravidade

- **BLOQUEADOR:** trava ou estraga a campanha.
- **GRAVE:** o jogador é punido ou enganado sem culpa, ou um sistema anula outro numa hora de história.
- **MÉDIO:** incoerência ou confusão que um jogador atento nota.
- **MENOR:** acabamento.

---

## 1. Os itens da R3, um por um

| Item da R3 | Situação | Prova |
|---|---|---|
| **B1** Fita da noite 4 com ela dormindo | **Resolvido.** O evento roda na hora, e só a fala espera. Com ela dormindo até o fim, o resultado é `fita`. A armadilha do gerador agora vale com ela dormindo: −15 de confiança e bloqueio de 296 s, e a fala sai quando ela acorda. | `t3_tape`: `docked with tape at 03:40: cond=asleep tape_home=true ... outcome=fita`. `t4_held` D: `trap=true lockout=296.0 trust=40 held=[{mara_say: m02.mara.generator}]`, depois `m02.mara.generator@02:03(drowsy)` |
| **G1** Falas dentro de `if/then` saem com ela dormindo | **Resolvido só na fala.** O `mara_say` aninhado agora espera (o `hold_zero` "quiet" e o `battery_low`). **Mas os efeitos que vêm junto rodam na hora, e na noite 4 ela continua indo embora dormindo (G1 abaixo).** | `t3_sleep` B: nenhuma fala dormindo. `t3_sleep` A40: `m04.mara.leave@03:15(asleep)` |
| **G2** Força bruta depois dos cortes | **Resolvido.** Depois de 14 tentativas, o domínio termina em 2, e `send_d1` não aparece. Para chegar a 0, as últimas respostas têm de ser acertos seguidos. | `t3_brute`: `tries=14 dodges=10 hold=2`, `send_d1 available=false hold=2` |
| **G3** Extintor some dentro de móveis | **Resolvido.** 448 largadas encostadas, **nenhuma** fora de alcance e nenhuma devolvida ao suporte. A maior distância do jogador foi de 0,61 m. | `t4_drop`: `tested=448 bad=0 sent home=0 max dist=0.61` |
| **G4** Pasta local diverge do remoto | **Não resolvido e pior** (G3 abaixo). | `git rev-parse HEAD` dá `2529907`, `origin` está em `12d9e7b` |
| **M1** Afirmação aberta segura a noite 5 | **Resolvido em parte.** Numa campanha fraca, sem prova na mão, a noite agora corre sozinha: o Eco chega em 868 s reais, contra 2760 antes. Numa forte com tudo respondido, chega em 72 s. **Mas a pressa passou a correr por cima de prova que ainda está por achar (G2 abaixo).** Com prova na mão e sem responder, continua 1× por ~41 min (M2 abaixo). | `t4_dead`, `t4_strong` |
| **M2** `Interactable` desligado tapa a mira | **Resolvido no código.** `hover_along` atravessa até 4 caixas desligadas (`player.gd:482-494`). O `t4_drop` usa a mesma função e achou todas as largadas. | |
| **M3** Relatório "held" | **Resolvido.** `end.operador.other.held` existe em EN e PT e não manda refazer o que o jogador fez. | `t4_text` |
| **M4** [V] não ensinado | **Resolvido.** `walkie.teach` sai como "[V] chama a Hellem de qualquer sala". Ele aparece toda noite, não só uma vez (MENOR 1). | `t4_text`, `station.gd:2134-2138` |
| **MENOR 1** (R3) "Rearmar" oferecido com fogo | **Não resolvido.** `_available_tasks` só olha `breaker_ok` (`radio_console.gd:1063`). | |
| **MENOR 2** (R3) Aviso `fire.hot` | **Texto resolvido:** agora diz "nos próximos minutos". | |
| **MENOR 3** (R3) [Q] ou B com o menu do rádio portátil | **Não resolvido.** `extinguisher.gd:311` lê `focus_exit` sem olhar o painel do rádio portátil. | |
| **MENOR 4** (R3) `fire.out` sem [Q] | **Não resolvido:** "O painel pode ser religado". | |
| **MENOR 5** (R3) `let_go` e `busy` dormindo | **Não resolvido.** `_say` direto, fora da espera (`simulation.gd:845`, `simulation.gd:897`). | |
| **MENOR 6** (R3) Falas atrasadas saem todas juntas | **Continua, e agora vale para toda fala segurada** (M1 abaixo). | `t4_burst` |
| **MENOR 7** (R3) `fire.spray` uma vez por quadro | **Não resolvido** (`extinguisher.gd:318`). | |

### Conferências sem problema

- **Salvar e carregar com `mara.held`:** depois de JSON → `from_dict`, `held=[{mara_say: m05.mara.confess}, {discover: F6}]` volta como Array. Ao religar a ventilação, ela acorda às 03:15 com `F6=true` e diz a fala uma vez só (`t4_held` B).
- **`discover` depois da fala na mesma lista:** só existem dois casos, H1 (noite 4) e F6 (noite 5). Nenhuma regra ou condição do jogo espera H1 na hora. O F6 só serve à E2.
- **`claims.answerable`:** com prova "queimada" (via K), a afirmação conta como respondível até o jogador tentar. A tentativa queima a prova, e a contagem cai. Não trava.
- **Erro depois de `all_cut`:** não há como o domínio estar acima de 3 com `event.all_cut` verdadeiro, porque esse evento só dispara com o domínio ≤ 3. O teto de 3 nunca **baixa** o domínio.
- **Falas de esquiva por afirmação:** as 5 têm EN e PT e voz em pt_BR. O EN cai para pt_BR, como as outras vozes.

---

## 2. Problemas encontrados

### GRAVE

#### G1. Noite 4: dormindo, a Hellem "vai embora da estação" ou "confessa" sem dizer nada, e a campanha leva isso adiante

- **O que acontece:** a correção segura só o `mara_say` e o `discover` seguinte. Os outros efeitos do mesmo ramo rodam na hora. O evento `hellem_hears` (`data/missions/m04/events.json:18-21`) dispara 22 s depois de L2. **O jogador consegue L2 tocando a fita do laboratório no deck com ela dormindo:** o efeito `tapes.lab_master` não é segurado.
- **Confiança < 60** (ramo `else`):
  - `hellem.left=true` e `mara.in_station=false` na hora;
  - como ela "não está mais na estação", `_she_sleeps()` fica falso e a fala `m04.mara.leave` sai **no mesmo instante**;
  - o corpo continua dormindo na cadeira (`mara_actor.gd:1127`, porque a `mara_condition` continua `asleep`);
  - o rádio portátil passa a dizer "Ela não está na estação";
  - ela só sai andando quando o CO₂ baixar;
  - na noite 5, ela não está.
- **Confiança ≥ 60** (ramo `then`):
  - `hellem.confessed=true` na hora, mas a fala e o H1 ficam esperando;
  - a noite já está "resolvida" (`settled_when`: robô atracado e fita em casa) e o relógio corre sozinho até o Eco;
  - se ela não acordar, a campanha leva `confessed: true` sem o jogador ter ouvido nada;
  - na noite 5, o jogo dá a carta C5 ("ela confessou") e pula a confissão da noite 5 (`hellem_confess` exige `not carry.confessed`);
  - o jogador nunca ouve a confissão, em nenhuma das duas noites.
- **Como reproduzir:** `t4_held.gd` A. Noite 4, ventilação desligada, ela dorme às 03:15, a fita fica em casa e a fita é tocada.
- **Evidência:**

  ```
  A trust=40: cond=asleep left=true in_station=false ... lines=[..., "m04.mara.leave@03:15(asleep,in=false)"]
  A trust=75 wake=false: confessed=true H1=false held=[{mara_say: m04.mara.confess}, {discover: H1}]
     end: outcome=fita ... results={ ..., "confessed": true, ... }
  ```

- **Correção:**
  - No dado, `hellem_hears` com `"when": {"all": [..., {"not": {"mara_condition": "asleep"}}]}`. É um evento por condição, então dispara sozinho quando ela acordar.
  - Revisar todo evento que tenha `mara_say` junto de `set_flag` sobre ela (`hellem.*`, `mara.in_station`) ou `emit`.
  - Teste: noite 4 dormindo, com a fita tocada, nos dois ramos. Esperar `hellem.left`/`confessed` nulos até ela acordar.

#### G2. Noite 5 (no `12d9e7b`): o relógio corre a ~200× enquanto ainda há prova da noite por achar

- **O que acontece:**
  - `answerable_claims` só conta prova **já descoberta** (`simulation.gd:1249-1258`, no commit).
  - Numa campanha fraca, depois de ganhar E1 (F5) e E2 (F6) e cortar a K, a E3 abre. A resposta dela (F2) está na gaveta da sala ao lado.
  - Como nada ainda é "respondível", `idle_when` fica verdadeiro e o `ClockPacer` acelera enquanto o jogador anda até a gaveta. Andar não é uma ação.
  - O mesmo vale para a fita nova (F3, da E5).
  - Cada evento interrompe a pressa, mas com 3 s de folga ela volta. Uma volta mais longa pela estação leva o Eco embora.
- **Como reproduzir:** `t4_misc.gd` 1 (campanha fraca, 20 s reais andando até a gaveta).
- **Evidência:**

  ```
  t=03:07 breaker=true hold=3 open=["E3"] answerable=[] F2=false idle=true
  drawer reached at 03:25
  ```

  18 minutos de jogo em 20 s reais. Sem a pressa, seriam 40 s de jogo.
- **Situação:** a pasta local já tem uma correção sem commit (`_still_findable`, que conta prova F… ainda por achar). **Ela não está no `12d9e7b`.** Depois do commit, confira:
  - que uma prova da Hellem (F6) com ela dormindo não segura a noite **para sempre**: hoje `_still_findable` aceita qualquer prova dela com `mara.in_station`, mesmo dormindo ou depois das 03:06 recusada;
  - que F3 só conta se o deck tiver energia.

#### G3. (R3 G4, pior) A pasta local não é o que vai para a loja

- **O que acontece:**
  - `HEAD` local está em `2529907` (trailer); `origin/audio-realista` está em `12d9e7b`;
  - continuam soltos `dev/_tmp_*` e `scripts/station/player.gd.orig`;
  - agora há também edições sem commit de outra sessão em arquivos de jogo, feitas durante a revisão.
- **Correção:**
  1. Alinhar a pasta com o remoto.
  2. Fazer commit (ou descartar) o trabalho em andamento.
  3. Fazer o build a partir de um checkout limpo do commit aprovado, rodando a suíte nele.

### MÉDIO

#### M1. As falas seguradas saem todas juntas e fora de contexto quando ela acorda

- **O que acontece:**
  - A noite 5 com ventilação desligada e religada às 03:30 dá `m05.mara.confess@03:45`, seguida, no mesmo instante, de `m05.mara.not_me@03:45`.
  - "Não sou eu" responde à ligação falsa das 03:25, 20 a 35 minutos antes.
  - Na noite 2, "Você desligou o gerador?" sai 10 minutos depois do apagão.
  - Se ela acordar perto do fim, as falas se perdem caladas (com `held_left` cheio). Isso é aceitável.
- **Como reproduzir:** `t4_burst.gd`.
- **Correção:** dar prazo às falas de reação (`"stale_after": 120` no `mara_say`) e descartar as vencidas ao soltar. Manter só as de conteúdo (as confissões).

#### M2. (R3 M1, o que restou) Com prova na mão e sem responder, a noite 5 roda a 1× por até ~41 min, sem nada que diga "responda"

- **O que acontece:**
  - Campanha forte: o jogador ganha E1 e E2, corta tudo e ouve "...está muito silencioso aqui dentro.".
  - E3, E4 e E5 abrem com carta na mão. Nada acelera, o que é coerente, porque ele pode responder.
  - Mas o único aviso são as cutucadas da Hellem (`data/nudges/m05.json`). Se ela estiver dormindo ou tiver ido embora, nada fala.
- **Evidência:** `t4_dead` "strong_stop": `last action at 315 real s (2445 s before eco); hurried 0.0 s; answerable=["E3","E4","E5"]`.
- **Correção:** uma nota no `all_cut` quando houver afirmação respondível ("Ele ainda fala. Você tem com o que responder."), ou cutucadas por nota quando `hellem_can_speak()` for falso.

#### M3. Lanterna acende para trás olhando para cima (teste novo, fora do commit)

- **O que acontece:** o `tests/integration/test_flashlight_look.gd`, criado pela outra sessão depois do `12d9e7b`, falha no código do commit: `[-0.80] expected > 0.7: the beam goes where he looks, not behind him`.
- **Situação:** não é mecânica de regra. Fica registrado porque a correção ainda não está no commit.

### MENOR

1. **O rádio portátil é ensinado toda noite, não "uma vez":**
   - `taught.walkie` é um flag da noite e não entra no `Locks.snapshot` (`station.gd:2134`);
   - o `create_timer(20.0)` corre mesmo com o jogo pausado.
2. **Depois dos cortes, um erro devolve o domínio de 2 para 3** já depois de "losing" e "dying". Às 04:00 ele diz `offer_strong` ("forte"). O resultado continua `silencio_real` (`t4_misc` 2). Sugestão: depois de `all_cut`, o erro não sobe acima do valor que tinha quando os cortes fecharam.
3. **`SAVE_VERSION` não mudou**, embora o formato do `scheduler` tenha mudado (`waiting` saiu). Um save do build da R3 com um evento "waiting" perde esse evento ao carregar, porque a hora dele já passou. Só afeta builds de teste.
4. **Itens da R3 sem mudança:**
   - "Rearmar" oferecido com fogo (`radio_console.gd:1063`);
   - [Q] ou B larga o extintor com o menu do rádio portátil aberto (`extinguisher.gd:311`);
   - `fire.out` sem [Q];
   - `let_go` e `busy` com ela dormindo (`simulation.gd:845`, `simulation.gd:897`);
   - `fire.spray` uma vez por quadro no log de intenções (`extinguisher.gd:318`);
   - os MENOR da R2b.

---

## Resumo

| Gravidade | Itens |
|---|---|
| BLOQUEADOR | Nenhum (o B1 da R3 foi resolvido). |
| GRAVE | G1: noite 4, ela vai embora ou "confessa" dormindo, e a campanha leva isso adiante. G2: noite 5, pressa por cima de prova por achar (corrigido na pasta, fora do commit). G3: a pasta local não é o que vai para a loja. |
| MÉDIO | M1: falas seguradas saem juntas e fora de contexto. M2: noite 5 a 1× sem aviso quando ela não pode cutucar. M3: lanterna para trás olhando para cima (teste novo). |
| MENOR | 4 itens |

PRONTO PARA LOJA: NÃO

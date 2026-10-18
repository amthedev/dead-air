# Revisão 5: mecânicas e bugs (5ª rodada)

_Revisor de mecânicas, 17/10/2026. Só leitura: nenhum arquivo do jogo foi alterado. Os scripts de prova estão em `/private/tmp/claude-501/r5mec/`._

## Como foi verificado

### Cópia limpa do `b8be443`

- **Criação:** `git worktree add --detach` do `b8be443` em `/private/tmp/claude-501/r5mec/tree`, seguido de `git lfs checkout`.
- **Cache:** o `.godot/imported` foi clonado da pasta local (cópia APFS). Depois rodou a importação headless da própria cópia.
- **Remoção:** a cópia foi apagada ao final (`git worktree remove`).
- **Janelas:** nenhuma janela do Godot foi aberta; tudo rodou com `--headless`.
- **Divergência da pasta local:** é conhecida e ficou fora da contagem, como pedido.

### Suíte GUT na cópia limpa

Rodou com `compress_textures`, importação e `gut_cmdln`: **580 de 580 passando**, 18 319 asserts, código de saída 0. O `test_flashlight_look.gd` agora está no commit e passa.

### Scripts usados

| Script | O que testa | Situação |
|---|---|---|
| `t5_still.gd` | Noite 5 de ponta a ponta com a Hellem na estação: confiança 45 ou 70, com ou sem confissão, com ou sem vídeo, com plano ou parado | Novo |
| `t5_misc.gd` | Noite 4: ela vai embora no meio da tarefa da antena | Novo |
| `t4_held`, `t4_burst`, `t4_dead`, `t4_strong`, `t4_misc`, `t4_text` | Os mesmos testes da R4 | Rodados de novo |
| `t3_tape`, `t3_sleep`, `t3_brute` | Os mesmos testes da R3 | Rodados de novo |

Todos rodam assim:

```
cd /private/tmp/claude-501/r5mec/tree
$GODOT --headless --path . ../runner.tscn -- /private/tmp/claude-501/r5mec/<script>.gd
```

### Legenda de gravidade

- **BLOQUEADOR:** trava ou estraga a campanha.
- **GRAVE:** o jogador é punido ou enganado sem ter culpa, ou um sistema anula outro num momento de história.
- **MÉDIO:** incoerência que um jogador atento percebe.
- **MENOR:** acabamento.

---

## 1. Os itens da R4, um por um

| Item da R4 | Situação | Prova |
|---|---|---|
| **G1.** Noite 4: dormindo, ela "vai embora" ou "confessa" | **Resolvido.** O `hellem_hears` espera ela acordar. Se ela dorme a noite toda, `confessed` e `left` ficam nulos, ela continua na estação na noite 5 e a confissão pode vir na noite 5, às 03:06, com confiança ≥ 60. O carry fica coerente. Se ela acorda depois, a fala sai na hora certa (`confess@03:17(drowsy)` ou `leave@03:17(drowsy)`). | `t4_held` A, `t3_sleep` A, `t3_tape` |
| **G2.** Pressa por cima de prova ainda por achar | **Resolvido.** A caminho da gaveta, `answerable=["E3"]` e `idle=false`. O jogador chega lá às 03:07 (antes, às 03:25). **Mas o `_still_findable` exagera para a prova F6 (G1 abaixo).** | `t4_misc` 1 |
| **G3.** Pasta local diverge | Conhecida e fora da contagem, como pedido. | |
| **M1.** Falas seguradas saem todas juntas | **Resolvido.** O "não sou eu" vencido foi descartado. Só a confissão sai, às 03:45, e sozinha. **Efeito colateral: veja M2 abaixo.** | `t4_burst` |
| **M2.** Prova na mão, sem responder: 1× por ~41 min, sem aviso | **Não resolvido** (M1 abaixo). | `t4_dead` strong_stop |
| **M3.** Lanterna para trás | **Resolvido.** O teste está no commit e passa. | GUT |
| **MENOR 1.** Rádio portátil ensinado toda noite | **Resolvido.** `Settings game/taught_walkie` é salvo em disco, e o timer não corre com o jogo pausado. Só aparece nas noites com ela na estação. | `station.gd:2134-2138` |
| **MENOR 2.** Erro depois dos cortes leva o domínio de 2 para 3 e gera `offer_strong` | **Não resolvido.** | `t4_misc` 2: `wrong: dodged hold=3`, `offer=["m05.ensaio.offer_strong"]` |
| **MENOR 3.** `SAVE_VERSION` | Continua 3. O `_at` novo tem padrão ao carregar, então não quebra nada. | |
| **MENOR 4.** `let_go`/`busy` dormindo | **Resolvido.** Essas falas agora esperam ela acordar. | `simulation.gd:723-726` |
| **MENOR 4.** `fire.out` sem [Q] | **Resolvido.** | `t4_text` |
| **MENOR 4.** "Rearmar" com fogo, [Q] com o menu do rádio portátil aberto, `fire.spray` a cada quadro | **Não resolvidos.** | `radio_console.gd:1066`, `extinguisher.gd:311`, `extinguisher.gd:318` |
| **Força bruta depois dos cortes** (R3) | Continua resolvido. | `t3_brute`: `tries=14 dodges=10 hold=2`, `send_d1 available=false` |

---

## 2. Problemas encontrados

### GRAVE

#### G1. Noite 5 com a Hellem na estação e confiança < 60: a E2 conta como "respondível" a noite inteira, e o relógio fica a 1× por ~25-30 min sem nada a fazer

**O que acontece:**

- `_still_findable` (`scripts/sim/simulation.gd:1287-1296`) considera a F6 (fonte "mara") como "ainda por achar" sempre que ela está na estação e acordada.
- Mas a F6 só vem do evento `hellem_confess` (`data/missions/m05/events.json:510`), que acontece **uma vez só, às 03:06**, e exige `trust_gte 60` e `not carry.confessed`.
- Se a confiança está abaixo de 60 às 03:06, o evento é pulado para sempre (`event_scheduler.gd:4`: "skipped if `when` is false then"). Mesmo assim, a E2 continua contando em `claims.answerable`.
- Com isso:
  - o `idle_when` nunca fica verdadeiro;
  - o `settled_when` nunca fecha;
  - o `ClockPacer` nunca acelera.
- O jogador responde tudo o que dá e espera do 03:50 até o Eco (04:12) a 1×.
- A cutucada da E2 (`m05.mara.nudge_e2_1`/`_2`) ainda diz "Você sabe o que aconteceu de verdade lá embaixo" e "Se você tem o que eu te contei... usa". Ele não tem: ela nunca contou.

**Antes e depois:**

- **R3 M1:** uma afirmação aberta segurava a noite 5. Corrigido na R4.
- **Agora:** o mesmo problema voltou por outro caminho. A correção da R4 G2 abriu um caminho novo para ele.

**Quando acontece (campanha comum de quem foi mal na noite 4):**

- Na noite 4, o resultado foi `cego` ou `fora_de_alcance`: sem fita e sem vídeo, ou seja, sem C4.
- Ou ela dormiu a noite 4 inteira, que é o caminho novo do `b8be443`, e a fita não veio.
- Ela não confessou (sem C5) e continua na estação.
- A confiança está abaixo de 60 às 03:06 da noite 5.

**Como reproduzir:** `t5_still.gd`, com a campanha fraca da noite 4 em `cego`, confiança 45 e Hellem presente. O plano responde E1 com F5, abre a gaveta e responde E3 com F2, toca a fita e responde E5 com F3.

**Evidência:**

```
answer E1 with F5 at 02:50 / E3 with F2 at 03:20 / E5 with F3 at 03:50
all answerable done at 03:50 scale=2.0 open=["E2","E4"] answerable=["E2"]
eco at 04:12
trust4=45 ... outcome=silencio_real real=2850.0      (dead=0: o "idle" nunca liga)
controle trust 70 (F6 vem às 03:06): real=1088.0; com C5: 984; com C4: 997
sonda: 03:10 trust=45 in=true cond=ok open=["E1","E2"] answerable=["E1","E2"] F6=false fired_confess=true
```

São ~1850 s reais a mais, e de 03:50 a 04:12 (~11 min reais, a escala é 2) não há nada a fazer. Num jogador real, que acha a gaveta e a fita mais cedo, o trecho morto passa de 25 min. O `t4_dead` "weak_stop" também mostra a noite fraca com ela presente passando de 868 s (na R4) para 2760 s, com `hurried 0.0`.

**Correção:**

- **No código:** em `_still_findable`, para uma prova "mara", conferir também que o evento que a revela ainda pode acontecer. Por exemplo, `not scheduler.has_fired("hellem_confess")` e `world.trust >= 60` para a F6. A F5 já é revelada às 02:40:05.
- **Mais limpo, nos dados:** um `"findable_when"` por sinal em `signals.json` (F6: `{"all": [{"not": {"flag": "event.hellem_confess"}}, {"trust_gte": 60}, {"not": {"flag": "carry.confessed"}}]}`), que o `_still_findable` avalia.
- **Teste:** a campanha acima, com `assert_lt(real, 1300)`. Os 3 testes de `test_dead_time.gd` só cobrem a Hellem **fora** da estação.
- **Cutucada:** a `nudge_e2_*` precisa de uma variante para quando não houver C5, F6 nem C4, que não fale de "o que eu te contei".

### MÉDIO

#### M1. (R4 M2, sem mudança) Com prova na mão e sem responder, a noite 5 roda a 1× por ~41 min, e nada diz "responda"

**Evidência:** `t4_dead` strong_stop:

```
last action at 315 real s (2445 s before eco); hurried 0.0 s; answerable=["E3","E4","E5"]
```

**O que falta:** o `all_cut` (`data/missions/m05/events.json:672`) ainda não dá nenhuma nota. Quando ela está dormindo ou já foi embora, nenhuma cutucada sai.

**Correção:** a mesma da R4. Uma nota quando houver afirmação respondível depois dos cortes, ou cutucadas em forma de nota quando `hellem_can_speak()` for falso.

#### M2. Noite 2: a armadilha do gerador com ela dormindo tira 15 de confiança sem nenhuma explicação

**O que acontece:**

- O `generator_trap` (`data/missions/m02/events.json:14`) aplica `trust: -15` na hora, e a fala `m02.mara.generator` fica esperando ela acordar.
- Para ela acordar, o jogador precisa:
  1. esperar o bloqueio de 300 s;
  2. religar o painel;
  3. esperar o CO₂ baixar.
- Isso leva ~600 s ou mais. Pelo `HELD_STALE` de 600 s, a fala é descartada como "vencida".
- Resultado: −15 de confiança em silêncio. Isso pode decidir a confissão das noites 4 e 5 (`trust_gte 60`).
- Além disso, ela "sabe" que o gerador foi desligado enquanto dormia.

**Evidência:** `t4_held` D:

```
trap=true lockout=296 trust=40 held=[{mara_say: m02.mara.generator, _at: 6781}]
woke 02:03 lines=[... "m02.mara.air@01:43(drowsy)"]
```

A fala do gerador não sai: ela acorda 600 s depois. Na R4, ela saía às 02:03.

**Correção (uma das duas):**

- `{"if": {"not": {"mara_condition": "asleep"}}, "then": [{"trust": -15}]}`, já que dormindo ela não viu nada;
- ou marcar a fala como de conteúdo, com um `"keep": true` no `mara_say` que o `_release_her_words` respeite.

### MENOR

1. **Noite 4: ela "sai da estação" no meio da tarefa da antena, e a tarefa termina depois.**
   - O `hellem_hears` dispara mesmo com uma tarefa em andamento.
   - Com confiança < 60, `left=true` e `in=false`, mas o `_update_task` continua e sai `m04.mara.antenna@03:01(in=false)`, com `k.antenna=true`.
   - Já existia antes.
   - Evidência (`t5_misc` 1): `antenna_go@03:00 → leave@03:00 → antenna@03:01(in=false)`.
   - Correção: no `when` do `hellem_hears`, `{"not": {"mara_task": ...}}`, ou cancelar a tarefa ao sair.
2. **Ela segura a alavanca B dormindo.** O `_update_hold` conta o tempo e pode provar o K8 com ela dormindo. Só a fala `let_go` espera. Correção: soltar a alavanca, sem fala, quando ela dorme.
3. **Fita da noite 4 tocada pelo jogador com ela dormindo.** Quando ela acorda, diz `m04.mara.tape_home` ("Vou colocar para tocar") para uma fita que já tocou. Logo depois vem a confissão ou a saída, no mesmo instante (`discovered_for L2 ≥ 22` já é verdade). Correção: descartar a `tape_home` segurada se o L2 já foi descoberto.
4. **Itens da R3/R4 ainda abertos:**
   - erro depois dos cortes gera `offer_strong`;
   - "Rearmar" oferecido com fogo (`radio_console.gd:1066`);
   - [Q] larga o extintor com o menu do rádio portátil aberto (`extinguisher.gd:311`);
   - `fire.spray` a cada quadro (`extinguisher.gd:318`).

### Conferências sem problema

- **Noite 4 dormindo a noite inteira:**
  - com a fita em casa, o carry leva `tape_home: true`, que dá a C4 na noite 5, e a E2 fica respondível de verdade;
  - sem a fita, cai no G1.
  - Em nenhum caso a campanha mente que ela confessou ou foi embora.
- **Descarte de falas:**
  - as únicas falas seguidas de `discover` (`tape_home` → L2, `m04.mara.confess` → H1, `m05.mara.confess` → F6) nunca são descartadas;
  - nenhuma regra espera a fala em si.
  - A única perda que importa é a do M2.
- **`_say` segurado nas tarefas:**
  - `_start_task` recusa com `asleep` antes de falar;
  - a interface desativa os botões (`hellem_talk.gd:104`, `radio_console.gd:805`);
  - a fala de início de tarefa nunca some;
  - `busy` não pode ser pedido pela interface.
- **Falas da Hellem fora da estação:** as chaves `.mara.` faladas na noite 1 (na ponte) não ficam esperando, porque `_she_sleeps` exige `mara.in_station`.
- **Salvar e carregar:** com `_at`, `held` volta como Array e a confissão sai uma vez (`t4_held` B).
- **F1 do Teo:** só conta se ele ligar. O `teo_call` exige `carry.m03 != perdidos` e chama até ser atendido.
- **F2 e F3:** sempre dá para achar (a gaveta e o deck dependem só do jogador).

---

## Resumo

| Gravidade | Itens |
|---|---|
| BLOQUEADOR | Nenhum |
| GRAVE | **G1:** E2 "fantasma" segura a noite 5 a 1× quando ela fica, com confiança < 60 e sem C4/C5. É uma regressão do `_still_findable`. |
| MÉDIO | **M1:** prova na mão, sem aviso (R4 M2). **M2:** −15 silencioso na armadilha do gerador com ela dormindo. |
| MENOR | 4 itens |

PRONTO PARA LOJA: NÃO

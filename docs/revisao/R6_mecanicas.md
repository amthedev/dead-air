# Revisão 6: mecânicas e bugs (6ª rodada)

_Revisor de mecânicas, 17/10/2026. Só leitura: nenhum arquivo do jogo foi alterado. Os scripts de prova estão em `/private/tmp/claude-501/r6mec/`._

## Como foi verificado

### Cópia limpa do `e3ea8b1`

- **Criação:** `git worktree add --detach` do `e3ea8b1` em `/private/tmp/claude-501/r6mec/tree`, depois `git lfs checkout`.
- **Cache:** o `.godot/imported` foi clonado da pasta local (cópia APFS). Depois rodaram o `compress_textures` e a importação headless da própria cópia.
- **Remoção:** a cópia foi apagada ao final (`git worktree remove`).
- **Janelas:** nenhuma janela do Godot foi aberta; tudo rodou com `--headless`.
- **Divergência da pasta local:** é conhecida e ficou fora da contagem, como pedido.

### Suíte GUT na cópia limpa

**584 de 584 testes passando**, 18 330 asserts, código de saída 0. O commit diz 583; o teste a mais é o `test_hellem_sets_off`.

### Scripts usados

| Script | O que testa | Situação |
|---|---|---|
| `t6_spray.gd` | Fogo aceso por dois desarmes de verdade; rajadas de jato quadro a quadro (escala 1× e 2×); salva; refaz pelo `Sim.replay_state`. Compara o jogo, o replay do log coalescido e o replay de um log quadro a quadro montado à parte. | Novo |
| `t6_ext.gd` | Estação m02 com o painel pegando fogo. Grade de 0,25 m em volta do fogo: em cada ponto onde o corpo cabe e o fogo está a até 3,2 m, mira e chama `reaches_fire()`. Anota o que bloqueia. | Novo |
| `t6_walk.gd` | Hellem anda entre todos os pares dos 10 lugares (home, panel, archive, cameras, cabinet, exit, k49, k49_pull, vestibule, gone) nas noites 2, 3, 4 e 5, ou seja, 360 trajetos. Mede se ela chega, o tempo contra o esperado, o giro parado, o erro no ponto final e saltos de posição. | Novo |
| `t6_trust.gd` | Armadilha do gerador (noite 2) com ela acordada, dormindo e acordando 60 s depois, e dormindo e acordando 900 s depois. Tem um salvar/carregar no meio. | Novo |
| `t6_menu.gd` | Extintor na mão, menu do rádio portátil aberto. Teclas Q, Esc, V, botão direito do mouse e B do controle. | Novo |
| `t5_still`, `t5_misc` | Os mesmos testes da R5 | Rodados de novo |
| `t4_held`, `t4_dead`, `t4_misc`, `t4_burst`, `t4_text`, `t4_strong` | Os mesmos testes da R4 | Rodados de novo |
| `t3_brute`, `t3_sleep`, `t3_tape` | Os mesmos testes da R3 | Rodados de novo |

Todos rodam assim:

```
cd <cópia>
$GODOT --headless --path . ../runner.tscn -- /private/tmp/claude-501/r6mec/<script>.gd
```

O `t6_walk` usa `../runner_long.tscn`, `--fixed-fps 60` e os argumentos `<missão> <lugares>`.

### Legenda de gravidade

- **BLOQUEADOR:** trava ou estraga a campanha.
- **GRAVE:** quebra o jogo, perde progresso, ou um jogador comum percebe como errado.
- **MÉDIO:** incoerência que um jogador atento percebe, ou um defeito latente.
- **MENOR:** acabamento.

---

## 1. Os itens da R5, um por um

| Item da R5 | Situação | Prova |
|---|---|---|
| **G1.** E2 "fantasma" segura a noite 5 a 1× (ela fica, confiança < 60, sem C4/C5) | **Resolvido.** O `hellem_confess`, pulado às 03:06, conta como disparado, e o `can_still_reveal("F6")` fica falso. Na sonda de 03:10, `answerable=["E1"]`, sem a E2. A noite fraca caiu de 2850 s para **1152 s** reais; o controle com confiança 70 dá 1088 s. | `t5_still` |
| **M1.** (R4 M2) Prova na mão, sem responder: 1× por ~41 min, sem aviso | **Não resolvido.** `strong_stop`: última ação aos 315 s, 2445 s antes do Eco, `hurried 0.0`, `answerable=["E3","E4","E5"]`. O `all_cut` (`data/missions/m05/events.json:672`) continua sem nota. | `t4_dead` |
| **M2.** Armadilha do gerador dormindo tira 15 sem explicação | **Resolvido.** Veja o detalhe logo abaixo da tabela. | `t6_trust`, `t4_held` D |
| **MENOR 1.** Ela sai no meio da tarefa da antena e a tarefa termina depois | **Resolvido.** `antenna_go@03:00 → leave@03:00`, `task={}`, `antenna=<null>`. | `t5_misc` 1 |
| **MENOR 2.** Ela segura a alavanca B dormindo | **Não resolvido.** O código não mudou: `_update_hold`, `scripts/sim/simulation.gd:923`. | código |
| **MENOR 3.** `tape_home` dita depois da fita já tocada | **Não resolvido.** `m04.mara.tape_home@04:10` e `m04.mara.leave@04:10` saem juntas. | `t3_tape` |
| **MENOR 4a.** Erro depois dos cortes gera `offer_strong` | **Não resolvido.** `wrong: dodged hold=3`, `offer=["m05.ensaio.offer_strong"]`. | `t4_misc` 2 |
| **MENOR 4b.** "Rearmar" oferecido com fogo | **Resolvido.** `radio_console.gd:1065` | código |
| **MENOR 4c.** [Q] larga o extintor com o menu aberto | **Resolvido.** Veja o detalhe logo abaixo da tabela. | `t6_menu` |
| **MENOR 4d.** `fire.spray` a cada quadro no log | **Resolvido**: um registro por rajada. **Mas veja o M2 novo.** | `t6_spray` |

**Detalhe do M2 (armadilha do gerador):**

| Caso | Confiança antes → depois | Fala |
|---|---|---|
| Acordada | 55 → 40 na hora | sai |
| Dormindo, acorda 60 s depois | 55 → 40 | `m02.mara.generator` sai junto |
| Dormindo, acorda 900 s depois | fica 55 | descartada junto |

O salvar/carregar no meio preserva o `{"trust": -15}` segurado.

**Detalhe do MENOR 4c ([Q] com o menu aberto):** com o menu do rádio portátil aberto, Q, o botão direito e o B do controle não largam o extintor. Esc e V fecham o menu e também não largam.

**Força bruta (R3):** continua resolvida. `tries=14 dodges=10 hold=2`, `send_d1 available=false`.

---

## 2. Regressões procuradas

### Replay e save com o jato coalescido

- **Save normal (mesma versão):** usa `from_dict`. O log não é refeito, então não muda nada.
- **Save de outra versão:** passa pelo `replay_state`, e aí há defeito (o **M2 novo**, abaixo).

### O jato em toda a sala e através de parede (`t6_ext`)

- **Na sala do painel:** 202 pontos onde o corpo cabe dentro do alcance; **178 apagam**.
- **Os 24 que não apagam** estão todos do outro lado da parede em z = 1,15 (o corpo `@StaticBody3D@68`, de x −11,5 a −8,75) ou do `@StaticBody3D@240`, em z = 0,93, na mesma divisa.
- **Atrás do painel:** nenhum ponto apaga.
- **Conclusão:** o jato apaga de todos os pontos da sala e nunca atravessa parede.
- **Ressalva menor:** veja o MENOR 2 novo.

### Eventos que revelam prova de outra fonte

- **Única prova "mara" ainda em jogo:** a F6, revelada só pelo `hellem_confess`. A F5 vem no evento de abertura, dentro de `if mara.in_station`; quando ela não está, o evento marca "disparado" e a F5 deixa de contar.
- **Outras fontes:** F1 (Teo), F2 (gaveta) e F3 (fita K) não passam pelo `can_still_reveal` e não mudaram.
  - O `teo_call` é sempre agendado quando `carry.m03 != perdidos`, exatamente a condição do `_still_findable`.
- **Revelações seguradas:** nenhum outro evento põe `discover` ou `trust` depois de um `mara_say`. Varri todos os `events.json`: só `generator_trap`, `tape_home`, `hellem_hears` e `hellem_confess` têm isso. O segurar e descartar não pega prova de terceiros.
- **F6 segurada no sono:** ela segura a E2 como respondível enquanto dorme. Não gera tempo morto, porque com ela dormindo o ar está ruim e `building=true` já segura o relógio (`t4_held` C). Fica coerente: a prova vem quando ela acordar.

### Hellem andando (`t6_walk`, 360 trajetos)

- **Resultado:** 360 de 360 chegaram, **nenhum sinalizado**.
- **Giro parado:** no máximo 1,4 s.
- **Pior atraso:** 3,1 s acima do esperado, em `gone→exit`, por causa do giro inicial.
- **Ponto final:** erro de no máximo 0,05 m.
- **Saltos:** nenhum salto de posição acima de 2 cm por quadro.
- **Giro "para sempre" da R5:** não volta.

### Extintor, menus e console

Q, botão direito e B do controle não largam o extintor com o menu do rádio portátil aberto. Na console continua o desvio de `_was_at_console` (R4). Papéis não abrem com o extintor na mão (`player.gd:181`).

### Tarefa cancelada quando ela sai

- **Quando cancela:** só quando `mara.in_station` fica falso fora de uma tarefa `away`.
- **A `descend_k`** é `away` e não é cortada.
- **No Eco:** o `hellem.lost_k` vale enquanto a tarefa existe.
- **Na noite 4:** a `cut_k49` não pode estar em andamento quando o `hellem_hears` dispara, porque ele depende da L2, que depende da porta aberta.

---

## 3. Problemas encontrados

### BLOQUEADOR

Nenhum.

### GRAVE

Nenhum.

### MÉDIO

#### M1. (R4 M2 / R5 M1, sem mudança) Prova na mão, sem responder: a noite 5 roda a 1× por ~41 min e nada diz "responda"

**Evidência** (`t4_dead`, `strong_stop`):

```
last action at 315 real s (2445 s before eco); hurried 0.0 s; answerable=["E3","E4","E5"]
```

O `weak_stop` mostra o mesmo, com 1965 s parados.

**Onde:**

- `data/missions/m05/events.json:672` (`all_cut`, sem nota);
- as cutucadas exigem `hellem_can_speak()`.

**Correção:** uma nota quando houver afirmação respondível depois dos cortes. Ou cutucadas em forma de nota quando ela estiver dormindo ou fora.

#### M2 (novo, latente). Replay de save de outra versão: o jato coalescido deixa o painel pegando fogo depois que o jogador o apagou

**O que acontece:**

- `Simulation.apply` (`scripts/sim/simulation.gd:263-270`) junta a rajada num registro só. Esse registro fica com o `t` do **último** quadro e com o `dt` somado.
- O `Sim.replay_state` (`scripts/autoload/sim.gd:72-90`) roda `fire.update(step)` até esse `t`, sem jato.
- Com isso, o fogo **recresce** (+0,08/s) e o `burning_for` cresce durante toda a rajada.
- Só depois disso o jato inteiro é aplicado de uma vez, e não basta.

**Evidência** (`t6_spray`):

| Caso | No jogo | Replay do log coalescido | Replay de um log quadro a quadro |
|---|---|---|---|
| G: jato logo ao acender, até apagar | `state=out` | **`burning=true str=0.29`** | `state=out` |
| H: 3 s de espera, depois jato até apagar | `out` | `burning str=0.16` | `burning str=0.16` |

O caso H mostra que o replay **já** divergia antes. Ele mede o fogo em segundos de jogo (escala 2×), não em segundos reais. A coalescência piora a divergência e faz falhar até o caso simples G.

**Quando acontece:** só ao carregar um save escrito com outro `SAVE_VERSION`, ou seja, depois do primeiro patch na Steam que mude a versão. Hoje não há saves antigos. Por isso é MÉDIO, e não GRAVE. No primeiro patch, quem salvou depois de apagar o fogo carrega o jogo com o painel queimando, e ele se espalha em 75 s.

**Correção (uma das três):**

- gravar no registro o `t` do **primeiro** quadro da rajada (não atualizar `last["t"]`);
- melhor: guardar o tempo real do fogo (`rt`) a cada intenção e usá-lo no `fire.update` do replay;
- ou guardar o estado do `PanelFire` no log e restaurá-lo no replay.

**Teste:** o caso G acima, com `assert_false(Sim.sim.fire.burning())` depois do `replay_state`.

### MENOR

1. **(R5) Ela segura a alavanca B dormindo.** `_update_hold` (`scripts/sim/simulation.gd:923`) conta o tempo, e o K8 pode ser provado com ela dormindo. Correção: soltar a alavanca, sem fala, quando ela dormir.
2. **(novo) O jato atravessa a caixa do próprio painel pelo lado.**
   - `reaches_fire` exclui **todas** as colisões filhas do console (`extinguisher.gd:344`), inclusive as caixas de 2,27 a 4,24 em z.
   - Em 5 pontos colados na parede, ao lado do armário (no plano da face, local z 0,04), o raio passa ~0,8 a 1,2 m por dentro da caixa lateral e apaga.
   - Pouco visível, porque as chamas ficam para fora da face.
   - Correção: excluir só a caixa do painel e checar `(-console.basis.z)·to < 0`, para mirar de frente.
3. **(R5) A `tape_home` sai depois da fita já tocada**, junto com a saída: `m04.mara.tape_home@04:10`, `m04.mara.leave@04:10`. Correção: descartar a fala segurada se a L2 já foi descoberta.
4. **(R3/R4) Erro depois dos cortes gera `offer_strong`** (`t4_misc` 2: `hold=3`).
5. **(novo) Controle: o B não fecha o menu do rádio portátil.**
   - O `ui_cancel` só tem Esc (`InputMap` mostra `["Escape"]`), e o menu fecha com `ui_cancel` ou `walkie` (`hellem_talk.gd:83`).
   - No Steam Deck, o B não faz nada e só o Back fecha.
   - Correção: aceitar `focus_exit` para fechar.
   - Cuidado: o fechamento acontece na fase de entrada. No mesmo quadro, o `Input.is_action_just_pressed("focus_exit")` do extintor veria a entrada do player já ligada e largaria o extintor. Para evitar isso, marque `_was_at_console = true` (ou um "engolir este Q") ao fechar.

### Conferências sem problema

- **Salvar e carregar:** com a confiança segurada, ela volta e é aplicada uma vez (`t6_trust`).
- **Confissão segurada:** com `held` vindo do JSON, a confissão sai uma vez ao acordar (`t4_held` B).
- **Noite 4 dormindo** (`t3_sleep`, `t4_held` A): o carry fica coerente e ninguém "confessa" nem "vai embora" dormindo.
- **Falas acumuladas:** não saem todas juntas ao acordar (`t4_burst`).
- **Textos:** EN e PT corretos para `ext.how`, `fire.out`, `fire.hot` e `walkie.teach` (`t4_text`).

---

## Resumo

| Gravidade | Itens |
|---|---|
| BLOQUEADOR | Nenhum |
| GRAVE | Nenhum. O G1 da R5 está resolvido. |
| MÉDIO | **M1:** prova na mão sem aviso (pendente desde a R4). **M2:** replay de save antigo reacende o fogo apagado, latente até o primeiro patch que mude o `SAVE_VERSION`. |
| MENOR | 5 itens |

PRONTO PARA LOJA: SIM

# Revisão 2: mecânicas, sistemas, bugs e conflitos

_Revisor 2, 17/10/2026, branch `audio-realista` com as mudanças ainda sem commit. Só leitura: nenhum arquivo do jogo foi alterado._

## Como foi verificado

- **Testes:** `tools/run_tests.sh` rodou com **559/559 passando**, código de saída 0 e 18 093 asserts, em ~10 min.
  - Os testes **não cobrem** quase nenhum dos conflitos abaixo.
  - O teste do fogo chega a pular uma regra real do jogo (veja o item 2).
- **Simulações headless:** escrevi scripts temporários no meu scratchpad, rodados com `$GODOT --headless --path . --script ...`. Eles fizeram três coisas:
  1. rodaram a `Simulation` das 5 noites, com um jogador parado e com um jogador que rearma o disjuntor assim que pode;
  2. forçaram o fogo do painel nas noites 1 e 2;
  3. montaram a estação real (`station.tscn`) para medir a mira do extintor e o que o raio de interação do jogador acerta.
- **Legenda de gravidade:**
  - **[CRÍTICO]** estraga a noite ou a campanha;
  - **[ALTO]** o jogador é punido sem ter culpa, ou um sistema anula outro;
  - **[MÉDIO]** confunde ou quebra a coerência;
  - **[BAIXO]** acabamento ou risco.

---

## [CRÍTICO] 1. Na noite 1, o fogo do painel apaga a estação até o fim da noite, sem saída

- **O que acontece:** o fogo que se espalha desliga o gerador (`panel_fire.gd:54-57`, `power.generator_on = false`). O único botão que religa o gerador é o "gen" do painel de energia, e ele **só é criado quando a noite tem o registrador** (`power_console.gd:109-125`, `chapter2 := ...ids().has("recorder")`). A noite 1 (`m01/power.json`) não tem registrador, então lá **não existe como religar o gerador**.
- **Como reproduzir (simulado):** `Simulation.create("m01")`, depois ligar a bomba, desarmar o disjuntor e rearmar após o bloqueio de 30 s, três vezes seguidas. O painel pega fogo às 03:03. Se o jogador esperar 76 s de jogo antes de apagar:
  - `generator_on=false`;
  - depois de apagar, `radio powered=false`, `lights=false`;
  - nos 3000 s seguintes, nenhuma das 4 falas foi ouvida (`heard=0`).
- **Por que importa:** a noite 1 é o tutorial, e o próprio trailer mostra "ligar a bomba e derrubar o disjuntor". Um jogador que experimenta três vezes queima o painel. Se ele demorar ~37 s reais para achar o extintor, fica sem rádio e sem a Hellem até o Eco, e perde a noite.
  - Depois que a Hellem chega a salvo, o relógio corre 45× (`sim.gd:144-153`, `SKIP_SPEEDUP`). Nesse trecho o fogo se espalha em menos de 1 s real, e não há como chegar a tempo.
- **Correção sugerida:** qualquer uma destas:
  - (a) o fogo não existir na noite 1 (um campo `panel_fire: false` no `mission.json`);
  - (b) o botão "gen" existir em todas as noites;
  - (c) o espalhamento não desligar o gerador, só manter o painel queimado até ser apagado.

  Além disso, o fogo precisa contar como "momento ao vivo": enquanto `fire.burning()`, nenhuma aceleração (viagem 4×, espera 12×, salto 45×).

## [CRÍTICO] 2. Na noite 2, o fogo "por culpa do jogador" acontece sem culpa e dispara a armadilha do gerador

- **Quatro conflitos somados:**
  - **a) A carga fantasma desarma sozinha.** Às 02:20, o `phantom_2` (`m02/events.json:4`) leva a demanda a 13/12 e desarma o disjuntor. Isso já conta como a primeira de três "sobrecargas" (`power.breaker_tripped → fire.on_trip`, `simulation.gd:79-80`). O jogador confuso desliga as luzes, rearma e religa as luzes. Na simulação, foram **duas tentativas de religar as luzes e o painel pegou fogo às 02:21**.
  - **b) A Hellem rearma o painel em chamas.** O efeito `reset_breaker` da tarefa dela (`simulation.gd:613-614`) chama `power.reset_breaker()` direto, sem o bloqueio `fire.burning()` que só existe na intenção do jogador (`simulation.gd:266-267`). E o rádio oferece "rearmar o disjuntor" enquanto o painel queima (`radio_console.gd:1060`).
    - Simulado: o jogador recebe `{"ok": false, "reason": "fire"}`, pede à Hellem, e depois da tarefa `breaker_ok=true burning=true lights powered=true`. A estação volta a ter luz com o painel pegando fogo.
  - **c) O espalhamento dispara a armadilha do gerador.** Quando o fogo se espalha (`generator_on=false`), o evento `generator_trap` (`m02/events.json:14`) dispara como se o jogador tivesse desligado o gerador de propósito:
    - a Hellem diz "Você desligou o gerador?";
    - **confiança −15**, que segue para as próximas noites;
    - a flag `trap.generator`;
    - **300 s de bloqueio** (`blackout`), que continuam mesmo depois de o fogo ser apagado. Simulado: depois de apagar, `reset → locked_out, lockout_left=275`.
  - **d) O tempo do fogo é tempo de jogo.** Se a Hellem estiver andando (por exemplo, indo rearmar o painel a pedido do jogador), o relógio corre 4×, e os 75 s até o espalhamento viram ~9 s reais.
- **Detalhe da regra:** o comentário em `panel_fire.gd:15-16` diz que "dois desarmes em ~18 s queimam". Isso **nunca acontece**, porque o disjuntor fica bloqueado por 30 s depois de cada desarme (`trip_lockout_seconds`):
  - dois desarmes, o mais rápido possível, dão calor 0,85 (simulado: `B: two trips, 30 s apart: heat=0.85 burning=false`);
  - a regra real é **três desarmes em ~1 minuto de jogo**.
  - O teste `test_one_trip_does_not_burn_two_quick_ones_do` (`tests/unit/test_panel_fire.gd:5-12`) põe `breaker_ok = true` à mão, pulando o bloqueio. Por isso ele passa testando uma regra que o jogo não tem.
- **Por que importa:** o fogo foi pedido como "só se o jogador errar", mas a noite 2 é justamente a noite em que a estação desarma sozinha e o quebra-cabeça convida a testar cargas. O jogador perde confiança da Hellem e é acusado de algo que não fez.
- **Correção sugerida:**
  - Só desarmes **causados pelo jogador** (`power.switch` ou `power.feeder` que retornam `"tripped"`) aquecem os contatos. A fantasma, o religador e os desarmes da história (`trip_breaker`, `blackout`, a soltura da Hellem) não aquecem.
  - O efeito `reset_breaker` respeita `fire.burning()`, e a tarefa some do menu enquanto o painel queima.
  - O `generator_trap` exige `not fire.spread_done`, ou o espalhamento usa uma flag própria.
  - Corrigir o comentário e o teste para a regra real.

## [ALTO] 3. Apagar o fogo com [E] ou o clique entra no painel de energia ou mexe no disjuntor

- **O que acontece:** o extintor espirra com `Input.is_action_pressed("interact")` (`extinguisher.gd:200-203`, lido direto). O jogador, no mesmo [E] ou clique esquerdo, também usa o que a mira encontra (`player.gd:179-181`), e o fogo fica **no próprio painel**, ao lado da alavanca do disjuntor e da tela.
- **Medido na estação real** (jogador a 1,4 m do fogo, 441 direções de mira): **65 das 405 miras que alcançam o fogo** também apontam para `console.breaker` (37) ou `console.power` (28).
  - Com `console.power`, o jogador entra no console e `extinguisher.gd:194` corta o jato.
  - Com a alavanca, ele tenta rearmar o painel e recebe a recusa.
- **Outros pontos:**
  - Sair de qualquer console com Q, Tab ou o botão direito **solta o extintor no chão** no mesmo quadro. O `player.gd:201` trata o `focus_exit` e zera o `console`, e depois o `extinguisher.gd:196` vê `is_action_just_pressed("focus_exit")` com `console == null`.
  - Dentro de um console, o corpo e o bico continuam presos à câmera (`player.camera.add_child`), na frente da tela.
- **Por que importa:** no momento de maior pressão, o controle principal faz duas coisas ao mesmo tempo.
- **Correção sugerida:** com o extintor na mão, o `Player` ignora `_hover` (sem prompt nem `use`), e o extintor fica com o `interact`. Também:
  - esconder o extintor ou proibir entrar em console com ele;
  - consumir o `focus_exit` que já foi usado para sair do console.

## [ALTO] 4. Os ruídos atrás da parede podem deixar o som ambiente mudo até fechar o jogo

- **O que acontece:** `anomalies.gd:86-91` baixa o barramento global "Ambience" em −40 dB e só o devolve depois da última batida (~25 s depois, `anomalies.gd:76`), por um tween do próprio nó.
- **Como reproduzir:** na noite 2, depois de 240 s reais, durante o silêncio:
  - apertar F9 (`station.gd:2262`), "Carregar" ou "Menu principal" na pausa, ou a noite acabar;
  - o nó é destruído e o barramento **fica em −40 dB**. O volume do barramento é global e o `Settings` só o aplica ao mudar o controle.
  - Resultado: gerador, ventilação, zumbido da sala e o som do Eco (`station.gd:2297`, barramento Ambience) somem em todas as noites seguintes.
- **Outros pontos:**
  - Se o jogador mexer no controle de Ambience durante o silêncio, a volta sobrescreve o ajuste dele com o valor antigo.
  - As batidas usam `get_tree().create_timer`, que por padrão roda com o jogo pausado: as batidas tocam por cima do menu de pausa.
- **Correção sugerida:** em vez do barramento global, abaixar só os players de ambiente da estação, ou um barramento filho próprio. Também:
  - restaurar no `_exit_tree()`;
  - timers com `process_always = false`.

## [ALTO] 5. Na noite 2 nova, a Hellem fica presa na alavanca até o fim da noite

- **O que acontece:**
  - `feeder_b_off` só põe `mara.at_lever = true`.
  - `b_now` segura o B por 20 s e solta, mas **não limpa a flag** (`m02/mission.json`, tarefa `b_now`).
  - O menu esconde `feeder_b_on` quando o B está fechado, e `feeder_b_off` quando `at_lever` está ligada (`radio_console.gd:1054-1059`).
  - Simulado: depois da segura, `B on=true at_lever=true`. A única tarefa que limpa a flag (`feeder_b_on`) nunca mais aparece no menu.
- **Consequência:** a Hellem fica parada no painel o resto da noite (`mara_actor.gd:1516`, `_wanted_spot → "panel"`). Ela não volta a sentar nem a beber, e fica na frente da alavanca e do fogo.
  - Medido na estação real: com ela no painel, o raio de interação do jogador **não alcança a alavanca em 6 de 15 posições**, nem o console em 3 de 15.
  - O `Interactable` desligado continua na camada de colisão e bloqueia o que está atrás (`interactable.gd:15-18`, `player.gd:467-474`). O mesmo vale para a caixa "Falar com a Hellem", de 0,7 × 1,7 m, presa nela.
- **Sem travamento definitivo:** a noite sempre termina no Eco (`test_every_night_ends_whatever_the_player_does` passa), e o K8 continua possível.
- **Correção sugerida:** `b_now` limpa `mara.at_lever` no fim da segura, ou o menu passa a oferecer "Pode largar a alavanca" enquanto `at_lever`. Também: um `Interactable` desligado sai da camada de colisão.

## [ALTO] 6. A "experiência a dois" do K8 pode ser feita sem a Hellem e sem energia

- **O que acontece:** `_update_hold` (`simulation.gd:834-838`) grava `k.pulse_with_b_open` sempre que o B está aberto num pulso. Não importa quem abriu o B, nem se o disjuntor está desarmado (a CAM-03 apagada não "pulou" quadro nenhum). A flag fica para sempre.
  - O jogador sozinho pode abrir o B no painel (7 s até o religador fechar) e acertar um pulso.
  - Depois, qualquer abertura do B, sem acertar pulso nenhum, libera o K8 na CAM-03.
- **Por que importa:** o enigma pensado pelo Allan ("o jogador tem que dar o 'agora' para a segura pegar um pulso") pode ser contornado por acaso.
- **Correção sugerida:** só gravar a flag quando `hold.B > 0` (a mão da Hellem) e `power.breaker_ok`. Também: o K8 exigir que o pulso aconteça na mesma segura em que a CAM-03 está sendo olhada.

## [ALTO] 7. Quando a Hellem solta o B, o disjuntor pode desarmar e aquecer o painel

- **Como reproduzir (simulado):** com o B aberto, a demanda cai para 9/12 e o painel mostra 3 unidades livres. O jogador liga o gravador e o carregador do robô. Quando ela solta, `set_feeder("B", true)` (`simulation.gd:833`) passa de 12 e desarma. Isso conta para o fogo (item 2).
- **Correção sugerida:** a soltura não aquecer os contatos, ou a Hellem avisar antes de soltar ("vou largar"). O `phantom_*` que acontece durante a segura tem o mesmo efeito.

## [ALTO] 8. A Hellem termina tarefas dormindo, e o rádio portátil [V] falha calado

- **Tarefas durante o sono:** `_start_task` recusa tarefas com CO2 alto (`simulation.gd:793`), mas `_update_task` (`simulation.gd:841-853`) **continua contando a tarefa já iniciada mesmo com ela "asleep"**. Ela termina o corte da K-49 ou segura o B dormindo, e diz a fala de "feito".
- **O rádio portátil:**
  - Abre a lista de tarefas sem conferir sono, ocupação ou ausência (`hellem_talk.gd:89-95`). O rádio grande desabilita os botões nesses casos (`radio_console.gd:805`).
  - Escolhida a tarefa, `Sim.intent` volta `asleep`, `mara_absent` ou `unavailable` e **nada acontece**, sem som nem legenda. A exceção é "busy", que tem fala.
- **Correção sugerida:**
  - a tarefa pausa (ou é abandonada) quando ela dorme;
  - o `HellemTalk` reusa a mesma regra de desabilitar e mostra o motivo.

## [ALTO] 9. Rádio portátil no controle: o direcional para cima abre e também fecha o menu

- **O que acontece:**
  - `walkie` = `JOY_BUTTON_DPAD_UP` (`input_setup.gd:25`);
  - o `ui_up` padrão do Godot também é DPAD_UP (o `project.godot` não o altera);
  - com o menu aberto, apertar "para cima" para navegar **fecha o menu** (`hellem_talk.gd:75`).
- **Outros pontos:**
  - Com o menu aberto e o extintor na mão, o clique num botão também espirra, porque o extintor lê `Input` direto.
  - O `_close()` religa sempre a física e o input do jogador (`hellem_talk.gd:112-117`), mesmo que outra coisa os tivesse desligado.
  - O [V] não aparece em nenhuma dica (`input_hints.gd:51`); o jogador só descobre nos ajustes.
- **Correção sugerida:** walkie em outro botão (por exemplo, o clique do analógico direito), ou ignorar o `walkie` enquanto o menu está aberto. Também pôr o [V] na lista de dicas.

## [MÉDIO] 10. Os vultos e sons imaginários não respeitam a história

- **Quando aparecem:** `mind_effects.gd` decide pelo `in_dark()` = luzes sem energia e lanterna apagada (`mind_effects.gd:93-95`). Não confere:
  - fim de noite (`Sim.sim.ended`), epílogo (`station.epilogue`) ou cartão de final;
  - a Hellem falando, ou legenda na tela;
  - os momentos ao vivo (`live_when`).
- **Situações de conflito:**
  - No capítulo 5, os desarmes da história (`trip_breaker` em `cut_riser`, `descend_k`, `lab_breaker`, `cut_station` e `eco_strike`) apagam a estação em momentos dramáticos. Um jogador sem bateria ganha passos, sussurros e chiado de rádio falsos por cima do ENSAIO e dos finais.
  - O chiado imaginário ("como se um rádio ligasse sozinho", `mind_effects.gd:170-171`) e os passos usam os mesmos sons que são pistas reais num jogo sobre sinais. O jogador perde a confiança no próprio ouvido sem saber que existe esse sistema.
- **Regras incoerentes:**
  - "Nunca dentro da luz" (`mind_effects.gd:174-175`) não está implementado: o vulto pode ficar na luz do fogo, da lanterna da Hellem ou do farol do robô.
  - A colocação não evita a Hellem (só testa colisão física).
  - Sentar em qualquer console no escuro **zera o medo** (`mind_effects.gd:102`, `console == null`), a 1/25 por segundo.
- **Acessibilidade:** "reduzir efeitos" (`access/reduce_effects`) não afeta o véu pulsante, o borrão, o coração nem o "slam" do estágio 3.
- **Correção sugerida:** desligar `_imagine` durante epílogo, fim de noite, legendas da Hellem e momentos ao vivo. Também:
  - não usar "static" nem "step" como sons imaginários (ou usar variações claramente diferentes);
  - testar se há luz no ponto do vulto;
  - respeitar "reduzir efeitos".

## [MÉDIO] 11. Dois extintores falsos na estação

- **O que acontece:** o modelo CC0 `korean_fire_extinguisher_01` continua decorando a sala do rádio (`station.gd:676`, em 3,62; −7,95) e o corredor (`station.gd:689`, em −1,75; 1,0). Só o da sala de energia pega (`station.gd:725`).
- **Por que importa:** o aviso "Pegue o extintor" leva o jogador ao extintor mais perto, que não faz nada, enquanto os 75 s correm.
- **Correção sugerida:** trocar os decorativos por `Extinguisher` ou removê-los.

## [MÉDIO] 12. A lanterna carrega sem energia e some do mundo enquanto carrega

- **O que acontece:**
  - `TorchCharger` carrega independentemente da energia (`torch_charger.gd:25-31`, `player_mind.gd:36-37`), inclusive no blecaute de 300 s da armadilha e com o gerador queimado.
  - A lanterna sai da mão (`lamp.visible = false`, `torch_charger.gd:42-45`), mas **não aparece no berço do carregador**, que só tem uma caixa e uma lâmpada.
  - A mão continua na pose "pendurada" vazia.
- **Bateria × outros sistemas:**
  - A bateria acaba em 9 min reais, mas o medo só conta quando a estação está sem luz, então na prática ela quase nunca importa.
  - Quando importa (blecaute longo), o carregador funciona sem energia, e o castigo some.
- **Correção sugerida:** carregar só com `power.is_powered(...)` de uma carga da oficina e mostrar o modelo da lanterna no berço. Avaliar uma luz de emergência na oficina para o jogador nunca ficar preso no escuro total.

## [MÉDIO] 13. Extintor e lanterna ao mesmo tempo

- **O que acontece:**
  - A lanterna está na mão direita (`player_body.hold_light`).
  - O corpo do extintor fica "baixo à direita" e o bico "na mão esquerda" (`extinguisher.gd:14-17`).
  - Com as duas coisas, a mão direita segura a lanterna e o corpo do extintor flutua sem mão. Isso vai contra o `ACABAMENTO.md` (contato real).
- **Também:**
  - o pó atravessa paredes;
  - `reaches_fire()` não testa linha de visão: dá para apagar o fogo de outra sala, a até 3,2 m (`extinguisher.gd:212-217`).
- **Correção sugerida:** pegar o extintor apaga e abaixa a lanterna (ou o contrário). Também: um raio da boca do bico até o fogo.

## [MÉDIO] 14. As anomalias contradizem a história e os relógios

- **O relógio parado:** o relógio da sala do rádio (`_clocks[0]`) para em 23:47 nas noites 3 e 5. Segundo o próprio comentário de `station.gd`, é por ele que o jogador lê a hora e quanto falta para o Eco.
  - No epílogo "operador" da noite 5, o passo `clocks` diz "Os relógios voltam para as três", mas o relógio parado não se mexe (`station.gd:1834-1839`, `continue`).
- **A placa do elevador × a chegada da Hellem:** a placa nova do elevador diz que o ar do túnel de serviço faz a pessoa desmaiar e que "ninguém desce" (`ui.csv:1118`). Na noite 1, pela rota "tunnel", a Hellem **sai do túnel de serviço** pelo bueiro (`mara_arrival.gd:115`).
- **A Hellem atravessa a grade do elevador:** a grade amarela vai até x = 9,19 (`DOCK.x + SHAFT/2 + 0,14`). A Hellem aparece em (9,3; 0; 6,35), a 12 cm de um poste em (9,19; 6,3), ou seja, atravessando a grade com o corpo.
- **Batidas e cadeira:**
  - As batidas recomeçam a cada carregamento, porque o `_t` não é salvo.
  - A posição "atrás da parede" é ±3 m do jogador, sem testar se há parede.
  - A cadeira gira em torno do próprio pivô sem checar o que está em volta.
- **Correção sugerida:** parar o outro relógio (o do corredor), ou deixar o epílogo mexer também no parado. Também:
  - ajustar o texto da placa (por exemplo, "só com máscara") ou a rota da Hellem;
  - afastar o ponto de saída da Hellem para x ≥ 9,6.

## [BAIXO] 15. Ar ruim e velocidade

- **O que acontece:** a partir de CO2 600 (ventilação desligada por 5 min reais), o jogador fica mais lento, até 1,0 m/s, e não corre. A partir de 1500, a Hellem dorme.
  - Na noite 2, desligar a ventilação é a forma natural de liberar 2 unidades contra a carga fantasma (sem `max_off_seconds` nas noites 2 a 5). A estratégia correta do quebra-cabeça leva, sem aviso, ao jogador lento e à Hellem dormindo.
  - Nada fica impossível: o fogo e o extintor estão a ~4 m.
  - O medidor de ar do painel (`power.air`) avisa, mas só a partir do drowsy.
- **Correção sugerida:** a Hellem comentar o ar ainda antes do drowsy (já existe `mara_drowsy`), ou o véu começar mais fraco e cedo, como aviso.

## [BAIXO] 16. Saves antigos e replay

- **O que acontece:** o `SAVE_VERSION` subiu de 1 para 3. Saves antigos são refeitos a partir das intenções (`save_system.gd:67-70`), mas a noite 2 mudou:
  - `read_meter` foi removida;
  - `feeder_b_off` já não abre o B;
  - `follow_cable` não dá mais o K4 e o K5.
- **Consequências:**
  - Um save antigo da noite 2 é refeito num estado diferente. O fogo também pode "acender" no replay sem os `fire.spray` correspondentes.
  - Bateria e medo não são refeitos, porque vêm de quadros reais e não de intenções. Ficam 100 e 0.
- **Impacto:** só afeta os saves do Allan, porque não há jogadores ainda.
- **Correção sugerida:** avisar "save de versão anterior: a noite recomeça" em vez de refazer silenciosamente noites cujas regras mudaram.

## [BAIXO] 17. Robô e elevador

- **O que acontece:** salvar com o elevador **subindo** grava `lift: "up"` e a posição do robô no meio do poço (`robot_console.gd:228-233`). Ao carregar, o robô fica no ar sobre o elevador já em cima, ou dentro do poço.
  - Ele se corrige na próxima vez que o console é usado (`robot_on_lift()` só olha x e z).
- **Retorno automático:** se o retorno termina depois que o jogador saiu do console, o elevador não sobe (`on_focus_exited` só sobe quando `not returning`), e o robô fica embaixo.
  - Não trava nada: ao voltar, o elevador já está embaixo.
- **Correção sugerida:** salvar `lowering`/`raising` como o destino, com o robô no destino. Também: subir ao fim do retorno se ninguém estiver no console.

## [BAIXO] 18. Higiene para a build

- **Arquivos fora do git:** **todos os sistemas revisados aqui estão fora do git**:
  - `panel_fire.gd`, `player_mind.gd`, `mind_effects.gd`, `anomalies.gd`, `hellem_talk.gd`, `torch_charger.gd`, `panel_fire_view.gd`, `drip_spot.gd`;
  - `data/anomalies.json`;
  - **a pasta `assets/audio/` inteira** (sfx e vozes).

  Uma build feita do `main` ou de um clone não tem nada disso.
- **Arquivos soltos:** `scripts/station/player.gd.orig`, `robot_console.gd.orig` e `dev/_tmp_*.gd/.tscn`. Os `.orig` estão dentro de `scripts/`.
- **JSONs reformatados:** `m02/mission.json` e `signals.json` foram reformatados em várias linhas (diff de ~400 linhas para poucas mudanças reais). Isso dificulta a revisão.

---

## Resumo dos conflitos "uma coisa anula a outra" (pedido do Allan)

| Sistema A | Sistema B | Conflito |
|---|---|---|
| Fogo do painel | Noite 1 (sem botão do gerador) | Estação apagada até o fim (1) |
| Fogo do painel | Carga fantasma, religador e soltura da Hellem | Fogo sem culpa do jogador (2, 7) |
| Fogo do painel | Tarefa "rearmar" da Hellem | Ela rearma o painel em chamas (2b) |
| Fogo que se espalha | Armadilha do gerador (noite 2) | Confiança −15 e 5 min de blecaute por algo que o jogador não fez (2c) |
| Fogo | Aceleração do relógio (4×, 12×, 45×) | O fogo se espalha em segundos (1, 2d) |
| Extintor ([E] ou clique) | Interação com consoles | Espirrar entra no painel ou mexe no disjuntor; sair de um console solta o extintor (3) |
| Batidas (anomalia) | Carregar, pausar, menu | Som ambiente mudo para sempre (4) |
| Segura do B | Menu de tarefas | A Hellem presa na alavanca a noite toda (5) |
| Hellem dormindo | Tarefas em andamento | Tarefa concluída dormindo (8) |
| Rádio portátil (DPAD ↑) | Navegação de menu (ui_up) | O menu fecha ao navegar (9) |
| Alucinações | Epílogo, ENSAIO, pistas sonoras | Sons falsos iguais aos reais em momentos de história (10) |
| Carregador | Blecaute | Carrega sem energia (12) |
| Placa "ninguém desce" | Hellem chegando pelo túnel | Contradição de história; ela atravessa a grade (14) |

## PRONTO PARA LOJA: NÃO

**Por quê:**

1. **O fogo do painel, sozinho, pode estragar a noite 1** (estação apagada até o fim, sem como religar o gerador).
2. Na noite 2, **o fogo pune o jogador por algo que o jogo fez**: a carga fantasma conta como sobrecarga, a Hellem rearma o painel em chamas, e o espalhamento dispara a armadilha do gerador com confiança −15 que segue para as próximas noites.
3. O **controle principal do extintor colide com a interação** dos consoles exatamente onde está o fogo.
4. Um **bug de áudio** pode emudecer o ambiente do jogo inteiro depois de um carregamento no momento errado.
5. Os testes passam (559/559), mas não cobrem esses cruzamentos, e o teste do fogo testa uma regra que o jogo não tem.
6. Os sistemas novos e a pasta de áudio **ainda não estão no git**, então uma build hoje sairia sem eles.

Os itens 1 a 4 corrigidos, com testes para cada cruzamento, e os itens 5 a 9 resolvidos, levariam a parte de mecânicas a um estado aceitável para a loja.

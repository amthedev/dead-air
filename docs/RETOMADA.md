# Retomada das sessões (troca de conta, 18/10/2026)

O Allan trocou de conta e as mensagens sumiram das sessões. Este arquivo diz, para cada sessão, onde ela parou e o que fazer ao reabrir. **Toda sessão lê este arquivo e o `docs/STATUS.md` ao começar.**

- **Histórico completo de cada sessão:** `~/.claude/projects/-Users-allanmatheus-jogo/<id>.jsonl`. Leia o fim, as mensagens do Allan e as últimas respostas.
- **Cópia de segurança de todo o trabalho sem commit em 18/10:** o ramo `snapshot-2026-10-18`. Para recuperar um arquivo: `git checkout snapshot-2026-10-18 -- <caminho>`.
- **Ramo de trabalho:** `audio-realista`. Juntá-lo ao `main` é decisão do Allan.
- **Disco:** estava em 593 MB livres. A cópia `/Users/allanmatheus/jogo-play` ocupa 16 GB e tem 5,3 GB de builds. Apagar esses builds espera o Allan. O commit dessa cópia ficou no ramo `play-launcher-defa693`, e o arquivo `docs/ITCH_LANCAMENTO.md` dela ainda não foi salvo.

## PROMPT_MESTRE missão Fase 0 (robô, túnel, mundo persistente, máquinas)
- Históricos: `7c1d89e7-…`, depois `4dac09c9-…`.
- **Feito:**
  - robô (2aa9f8f);
  - trancas do mundo persistente (dc0819c, 09fdc27);
  - física `Motion` (823f00c);
  - máquinas da estação com peso (f404052);
  - presets e comando `news` do Meshy (4b74c4a, 887f385);
  - documentação do Meshy atualizada em 18/10 (ce06adf).
- **O Allan mandou parar de mexer no robô.** Fica em aberto só se ele pedir: na Linha K, a fita mestra aparece duplicada por 1,2 s e o disjuntor do laboratório e o carrossel não têm peso.
- **Regras do Allan:**
  - agentes só quando ele pedir, no máximo 4;
  - no máximo 2 janelas do Godot (`tools/godot_slot.sh`);
  - antes de gerar no Meshy, rodar `meshy.py news`.

## IA para desenvolvimento de jogos 3D (Hellem, operador, cidade, UI, história)
- Histórico: `ce0ded04-…`. Todo o trabalho desta sessão está no GitHub, em `origin/audio-realista` (último commit dela: 2712b73; depois vieram defa693 e 442274f de outras sessões). Nada desta sessão ficou sem commit; o que difere na pasta local em `extinguisher.gd`, `mind_effects.gd`, `player_body.gd` e `simulation.gd` é de outras sessões.
- **Feito (16–17/10):**
  - oito rodadas de revisão para loja (relatórios em `docs/revisao/R1…R8`): mecânicas e design deram "PRONTO PARA LOJA: SIM"; o último grave do visual (o fogo) foi corrigido depois da R8;
  - fogo animado com chama filmada (CGHEVEN, CC0, crédito em `docs/CREDITS.md`) no painel e no bonde da CAM-04, com faíscas, fumaça e fuligem;
  - o vulto das alucinações virou um senhor (Meshy `elder-man`), homenagem ao pai do Allan: em pé ou sentado nas cadeiras do rádio e do mapa, com uma linha "Em memória" nos créditos;
  - 5 screenshots da loja em inglês e capa sem a silhueta (`dev/out/store`), proposta de texto em `docs/STEAM.md` §5 (aguarda o Allan);
  - templates de exportação 4.6.2 de Windows e Linux instalados; versões geradas em `builds/` (3,1 GB, ignorado pelo git). **Ficaram defasadas**: o lançador da sessão "Pontos cegos" (defa693) mudou como o jogo abre no Windows/Linux; gere de novo antes de testar;
  - PR #1 (`audio-realista` → `main`) aberto em https://github.com/amthedev/dead-air/pull/1. O push direto no `main` foi negado pela permissão; juntar é do Allan.
- **Último pedido do Allan (17/10, cortado pelo classificador):** pôr no site dos dubladores as falas que faltavam. **Conferido em 18/10: já está feito.** `dead-air-dublagem/data/lines.json` tem 296 falas, inclui todas as do jogo com voz (as 5 `m05.ensaio.dodge_E*` e as novas), e o repositório está igual ao `origin/main`.
- **Pendente (aprimoramentos, nada quebrado):**
  - o sinal `MaraActor.touched("drawer"|"shelf2")`: a estação já tem a alternativa (ela parada a menos de `TOUCH_NEAR`, `station.gd:hellem_touches`). O sinal exige o instante do toque de cada clipe, medido em captura;
  - recuar `SPOTS.cabinet` e `SPOTS.archive` ~20 cm (`mara_actor.gd`); rodar `test_station_m03` e os testes do arquivo depois;
  - `blast_door.scn` sem commit batendo na parede no `test_world_qa`: o arquivo é da sessão do mundo e das máquinas, não desta;
  - médios do visual (R8): a corneta do extintor parece uma bola preta em 1ª pessoa; os pés da Hellem deslizam um pouco ao começar e parar de andar.
- **Disco:** em 18/10 restam ~3 GB. `builds/` (3,1 GB) pode ir para a Lixeira, porque se refaz em ~10 min; isso espera o Allan.
- **Próximo passo:** com o Allan, aprovar o PR #1, gerar as versões de novo a partir do `main` e testá-las no PC do amigo; depois, os pendentes acima.

## Pontos cegos do projeto (playtests, Steam, saves, lançador)
- Histórico: `450616f4-…`.
- **Correção desta seção:** o mapa do túnel e o cabo K **já estão no `main`** (126980e, junto do play-merge f63ca11). As cópias de `tunnel_set.gd` e `line_k_set.gd` na pasta principal **não são deste trabalho**. São versões antigas, salvas no `snapshot-2026-10-18`, e um commit delas **desfaria** o cabo K, a correção da grade da noite 1, a otimização dos reflexos da água (`_mirrors_near_robot`) e o clipe Idle_9 da plataforma. O único trecho novo nelas são comentários sobre a alça dos fusíveis (outra sessão). **Não faça commit delas**; a versão certa é a do `main`. `robot_console.gd` e `data/locks.json` já estão iguais ao `main`.
- **Feito (14–17/10):**
  - testes sem tocar no perfil do jogador (7b46394);
  - dublagem: roteiro `docs/DUBLAGEM.md` e reprodução no jogo (e117b2d), volume das vozes;
  - noites 1–4 jogadas pela tela (`PLAYTEST_02/03.md`) e corrigidas;
  - dicas da Hellem (7c540ef);
  - relógio que acelera sozinho (6485014);
  - som × causa (11dec8a, 13b1b14);
  - porta K-49 cortada (cebbd1d);
  - corrente na CAM-02 (252d0d4);
  - ampliar com clique e repetir a partir da decisão (58ddeb8);
  - noite 4 (2176fc0);
  - `docs/DIVERSAO.md` e `docs/RELATORIO_15-10.md`;
  - trailer de história (e2c7181, `~/Downloads/DEAD_AIR_trailer.mp4`);
  - lanterna da mão nova e mirando pelo vidro (442274fd, no `main`).
- **Pendente:**
  - puxão da Hellem na porta K-49 (mão não fecha na alavanca; um clipe de puxar do Meshy custa 3–10 créditos);
  - robô da noite 4 (bateria em 0% ainda volta sozinha, projetor, "[E]" fora da câmera). O Allan mandou parar no robô; só retomar se ele pedir;
  - 4ª rodada da CAM-02 (patch em `dev/out/wip_cam02_round4.patch`);
  - acabamento do cabo K (risco nas emendas do tubo, borda da planta);
  - prancheta pega pela mão;
  - lanterna em movimento sem gravação conferida.
- **Decisões do Allan:** idas à sala de energia; conversa da Hellem nos momentos calmos; tela do rádio no Eco; apagar os zips de 13/10 e 14/10 em Downloads (2,4 GB).
- **Próximo passo:** nenhum trabalho meu em andamento. Esperar o pedido do Allan.

## Som realista para o jogo
- Histórico: `61ff568b-…`.
- **Pedido do Allan:** "som em tudo que faz som, realista"; e nos créditos da tela inicial, o nome dele em tudo, sem citar IA.
- **Feito (tudo commitado; dono do `scripts/autoload/audio_director.gd`):**
  - síntese física dos sons (relé, disjuntor, zumbido 50/100/200 Hz, ventilação, motor, maçarico, passos, pingo…), estilo Iron Lung — 44,1 kHz, loops seamless (`66903c6`);
  - créditos: "Um jogo de Allan Matheus" + seção Autoria (design, programação, modelagem 3D, arte 2D, som, música); Meshy/Claude removidos; licenças obrigatórias (Godot/fontes/plugins/Valve) mantidas (`60e29e0`);
  - proteção anti-duplicação por quadro e teto de vozes (`b0f7ef1`, `973e979`);
  - sons das peças mecânicas: `scrape`, `clank`, `creak`, `rattle` (`a1d683a`), `creak_loop` (rangido de porta modulável por velocidade) e `slam` (porta blindada) (`79acd05`);
  - sons de ambiente/mente: `cloth`, `cork`, `airless` (loop) + aliases `fire`/`spray`/`knock`/`whisper`/`breath`/`heartbeat` — nomes que gatilhos de outras sessões já chamam (`00c3485`).
  - **Director = 34 streams.** Mecanismo: `AudioDirector.stream(name)` usa `assets/audio/sfx/<name>.ogg` se existir, senão o sintético. Loops precisam de `loop=true` no `.import`.
- **Na `origin/main`:** créditos (`60e29e0`) e `creak_loop`/`slam` (`9208398`). **Local, não pushado:** `00c3485` (branch `audio-realista` ahead 19/behind 42).
- **Verificado:** estação e menu sobem limpos; análise espectral dos 34 sons; nenhum clipa; loops sem clique na emenda; inspetor-acabamento aprovou maçarico e disjuntor (som no quadro da causa); settings tem volume Radio/Ambience/SFX.
- **Divisão entre sessões:** EU mantenho o `audio_director.gd` (crio/mantenho streams); as outras conectam os gatilhos e me pedem nomes novos. NÃO edito os arquivos delas.
- **Pendente / próximo passo:**
  - decisão do Allan: push do `00c3485` (ou deixar ir junto no próximo push das outras sessões);
  - quando alguma sessão criar gatilho com nome de som novo, criar o stream no director (padrão: som no batente/contato, via sinais do `Motion`: `hit_stop`+`thud_db`, `clicked`, `gave`);
  - opcional: trocar os aliases (`fire`, `breath`, etc.) por síntese própria ou por `.ogg` reais quando fizer sentido.

## Lançamento: site, itch.io, launcher, servidor (a sessão do Claude que cuidou da venda)
- Históricos: `d86c3130-…`, `fcdb9b12-…`, `00ce1a5f-…`, `e9fad141-…`.
- **Feito (17–18/10):**
  - **Capítulo 2:** três caixas de fusível com placas trocadas, blecaute de 2 min (b49c741); estante K-49 empurrada pelo jogador, porta soldada, antena obrigatória no capítulo 4; curva do túnel e água alagada;
  - **jogador automático:** `dev/autoplay.tscn` (lógica, ~1 min) e `dev/autoplay_game.tscn` (jogo de verdade, fotos e travadas) jogam as 5 noites seguidas;
  - **site** `deadair.squareweb.app` (antes deadair-dublagem): página no estilo "maze", contagem para a Steam no meio da página (18/11/2026), plataformas e requisitos, perguntas, menu de celular, doação pelo LivePix, painel em `/aladim` (Licenças, Colaborações, Dublagem, **Erros**);
  - **itch.io** `allanmt-dev.itch.io/dead-air`: página pública, US$ 4,93; a descrição não fala de IA nem de créditos (a caixinha "AI disclosure" do itch segue marcada);
  - **launcher:** o itch vende só o launcher; depois do login ele baixa o jogo (release do GitHub `amthedev/dead-air-releases`, apontado por `admin_cli.py content`). Ativação pelo **link da compra do itch** (o servidor confere na API do itch) ou por chave DEADAIR-…; o login passa ao jogo por `user://handoff.cfg`; o mesmo computador assume a própria sessão (`device`);
  - **Windows/Linux:** os templates recusam `--main-pack`; o launcher se copia como DeadAirGame ao lado de DeadAirGame.pck (achado rodando o .exe no Wine em Docker: imagem `deadair-wine`, `colima start --vz-rosetta`);
  - **erros dos jogadores** vão sozinhos para o servidor (`ErrorReporter`, aba Erros, `admin_cli.py reports`);
  - instalador Windows (NSIS, `tools/installer/deadair.nsi`);
  - dublagem: todas as tomadas da Hellem (90) e do Lucas Gabriel (64) marcadas "usar".
- **Pendente:**
  - **quadrados pretos em grade** na imagem do PC do Lucas (AMD Radeon RX 550, Windows), perto da Hellem, sumindo quando ela sai (print de 18/10 01:51). Suspeitas: iluminação em clusters do Forward+ em placa AMD antiga, ou SSIL/SDFGI. Ideia: modo de compatibilidade (`--rendering-method mobile` ou sem SSIL/SDFGI) para placas antigas;
  - trocar a chave da API do itch e a ADMIN_KEY (as duas apareceram no chat).


## Versões publicadas pelo launcher (1.6 → 2.5, 18–20/10)
- Histórico: `fcd2d34e-…`, `3a1aed2b-…`, `a5c59ec4-…`, `d27a5860-…`. Releases em `amthedev/dead-air-releases`, apontadas por `admin_cli.py content`.
- **1.7:** os dois sustos e as crises de cada noite.
- **1.9:** a Hellem na voz da dubladora (179 tomadas) e o Lucas Gabriel como operador/ENSAIO.
- **2.0–2.3:** cenas de abertura de cada noite, manual visual, desempenho com MetalFX.
- **2.4:** corrigido o bug das vozes WAV de 24 bits ("voz da Hellem bugada", `VoiceLines._wav_from_bytes`) e reescritas as 98 dicas.
- **2.5:** vozes no barramento `VoiceRadio`.
- **Botão Atualizar:** um diálogo no jogo; "Atualizar" instala pelo launcher. **Falta o Allan subir o launcher novo no itch.**
- **Outros feitos de outras sessões:** página do itch como "acesso antecipado"; post da loja a 24,99; vídeo TikTok "Bistecone" (susto + gancho, `~/Downloads/DEAD_AIR_tiktok_bistecone.mp4`); vídeo "A câmera mente"; limpeza de disco (jogos apagados pelo Allan); PR #14 juntou tudo no `main` em 8de7c6b (20/10).

## Hellem com a perna machucada e reações (sessão `450616f4-…`, 19–20/10)
- **Feito (d8301da, bc86f4d, no `main`):** a perna quebrada na noite 1 continua nas noites 2–5 (flag `hellem.leg`); ela manca (`Injured_Walk`), fica parada sem apoiar a perna, gira pulando na perna boa, usa tala na canela (`leg_splint.glb`), recusa descer o duto K na noite 5 (`m05.mara.descend_leg`); as tarefas só terminam quando ela chega; ela vira para o operador e reage às revelações (eventos `hellem_react_*`). Testes em `tests/integration/test_hellem_continuity.gd`.
- **Pendente (precisa de créditos do Meshy; saldo 174, abaixo de 300 pede aprovação):** clipes de dor com a perna em alturas diferentes; clipes de duas pernas ainda tocando quando manca (alavanca, caneca, conversa, levantar); pés deslizando um pouco; lado interno de baixo da tala deixa a calça aparecer; ao sentar ela cruza as pernas (antigo).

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
- Histórico: `ce0ded04-…`.
- **Pendente segundo o STATUS:**
  - o sinal `MaraActor.touched("drawer"|"shelf2")`;
  - recuar `SPOTS.cabinet` e `SPOTS.archive` uns 20 cm;
  - o `blast_door.scn` batendo na parede no `test_world_qa`.
- **Último pedido do Allan (17/10, cortado):** pôr no site dos dubladores as falas que ainda faltam.
- _(a sessão completa esta seção)_

## Pontos cegos do projeto (playtests, Steam, saves, lançador)
- Histórico: `450616f4-…`.
- **Pendente:**
  - mapa do túnel que se desenha sozinho e cabo K na parede oeste (`robot_console.gd`, `tunnel_set.gd`, `line_k_set.gd` sem commit);
  - escolha dos fusíveis da Sala K em `data/locks.json` (sem commit).
- _(a sessão completa esta seção)_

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

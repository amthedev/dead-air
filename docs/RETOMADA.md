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
- **Recuperado:** o `audio_director.gd` foi salvo em 00c3485.
- _(a sessão completa esta seção)_

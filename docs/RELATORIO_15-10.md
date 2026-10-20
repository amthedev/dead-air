# RELATÓRIO — 14 e 15/10/2026: pontos cegos, coisas chatas e acabamento

_Sessão "Pontos cegos" e seus agentes. O que foi achado, o que foi corrigido (com o commit), o que ficou aberto e o que depende do Allan. Detalhes de cada partida em `PLAYTEST_02.md` e `PLAYTEST_03.md`; a análise de diversão em `DIVERSAO.md`._

## 1. Os erros mais graves (corrigidos)

| Erro | Efeito | Commit |
|---|---|---|
| Os testes gravavam no perfil do jogador | Toda rodada de testes apagava os saves do Allan e reescrevia a campanha com resultados de teste | 7b46394 (testes e ferramentas usam `user://_dev/<pid>/`) |
| Continuar uma noite salva | Montava a estação da noite 1 | 721f63a |
| Registrador da noite 2 | Pedia 30 s parado, sem aviso; foi onde o Allan travou | d4c2b93 |
| O jogo não abria (duas vezes) | Linhas no lugar errado (4e74705) e uma animação apagada por engano (887f385) | b5f6774, ef6e854 |
| Elevador do robô | O zumbido empilhava ~13 cópias que nunca paravam | 11dec8a |
| Música do menu entrando na noite | O zumbido do menu continuava na estação | d025ac3 |

## 2. O que ficou chato (e o que foi feito)

| O que era chato | O que mudou | Commit |
|---|---|---|
| Esperar segurando [T] sem nada a fazer | O relógio corre sozinho quando não resta nada e para em qualquer acontecimento. Espera morta: noite 2, de 74 min para 75 s; noite 3, 23 min → 58 s; noite 4, 35 min → 19 s; noite 5, 33 min → 84 s | 6485014 |
| Ficar travado sem saber o que fazer | A Hellem dá uma dica na voz dela depois de alguns minutos parado, e uma segunda mais clara (57 falas) | 7c540ef |
| Clicar e nada acontecer | ANALISAR, disjuntor bloqueado, alavanca, botões no Eco: tudo responde | 035797d, e7de402, a40523e |
| Achar o duto da Sala K no escuro | "BASE 12 m", fala da Hellem, cabo K na parede e planta do túnel que se desenha | 964484b, 126980e |
| Perder por 15 s na SE-07 sem entender | Arco mais tarde; o relatório diz a hora do desarme e a do arco | 1b56198 |
| Linha do tempo com letra de 9 px, cartões pulando, conferência engolindo a chamada | Letra ~16 px (720p), cartões novos no fim, a chamada é avisada e repetida | 1b56198 |
| Sintonizar o rádio com 14 cliques toda noite | Um botão leva à estação conhecida | a40523e, 9f7c7cc |
| Avisos sumindo antes de ler; HUD minúsculo em 1080p | Tempo pelo número de palavras; HUD escala em 1080p/1440p | a40523e, 1b56198 |
| "Repetir esta noite" jogava fora 36–82 min | Save antes de cada decisão grande e "Repetir a partir da decisão" | 58ddeb8 |
| Letra pequena no quadro, na parede e no registrador | Clique amplia | 58ddeb8 |
| "Confie em mim" sempre funcionava; jargão "(independente 1)" | Pede confiança 60; "1 fonte independente" explicado | 9d9a743 |
| Noite 4: bateria sem saída e revelação atropelada | A Hellem fala das células K e da antena; a revelação do nome tem o seu tempo | 2176fc0 |

## 3. Noites jogadas pela tela como pessoa

| Noite | Final | O que travou ou confundiu (corrigido) |
|---|---|---|
| 1 | A rota longa | Jargão, plano da Hellem, sintonia, aviso do portão (9d9a743) |
| 2 | Linha K isolada, 9/9 | Objetivo parado, rádio errado, deck, teclas do robô (4e74705, 964484b) |
| 3 | Viaduto; e incêndio | Objetivo depois do plano, quando desarmar, falas do Teo (b68ac09, 1b56198) |
| 4 | Fora de alcance; e gravado | Projetor, relatório de bateria (fa9342a, 2176fc0) |
| 5 | não jogada (Allan pediu para parar) | — |

## 4. Outras entregas

- **Dublagem:** roteiro por personagem em `DUBLAGEM.md` + planilhas (277 falas, 4 vozes). O jogo já toca os arquivos em `assets/audio/voice/pt_BR/` (e117b2d) e tem volume de vozes (ce696c2).
- **Som com a causa:** passos no contato do pé, relés e disjuntor no batente, luzes mudando quando a alavanca pousa, rangido seguindo a porta (11dec8a, 13b1b14).
- **Acabamento:** cadeira com colisão, objetivo compacto nos consoles, avisos fora das telas, halo da névoa, lâmpadas, porta K-49 cortada de verdade (cebbd1d), corrente visível na CAM-02 (252d0d4).
- **Análise de diversão** com os livros clássicos e jogos parecidos: `DIVERSAO.md`.

## 5. Aberto

- **Acabamento não aprovado pelo inspetor na última rodada:** cabo K (risco nas emendas, borda da planta, traço do cabo, borda em degraus), porta K-49 (o puxão da Hellem: mão não fecha na alavanca, puxão só de braço, a folha passa raspando nela), CAM-02 (corrente no limite da leitura; a 4ª rodada ficou pela metade e não entrou).
- **Robô (achados da noite 4):** com bateria em 0% ele ainda volta sozinho para a base (atalho); projetor (vídeo começa antes do toque, garra de baixo entra nas superfícies); "[E]" aceito fora da câmera; giro com latência.
- **Prancheta das anotações** sem a mão; ferrolhos da porta blindada não se mexem; a mão do operador chega à alavanca depois de ela virar (sessão das mãos).
- **Noite 5** não foi jogada pela tela.

## 6. Decisões do Allan

1. **Idas à sala de energia** nas noites 1, 2, 3 e 5: os comandos de campo desligarem aparelhos, ou 1 U a mais por noite? (Na noite 2 a energia é o quebra-cabeça.)
2. **Conversa da Hellem nos momentos calmos** (estilo Firewatch): mais vida, mais falas para dublar.
3. **Tela do rádio no Eco:** mostrar "SEM SINAL" ou chuvisco?
4. **Zip antigo de 13/10** em Downloads: pode apagar?

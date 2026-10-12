# CAPÍTULO 2 — Energia Fantasma

_Foco (DEAD_AIR §4): gerenciamento e engenharia. Dia 4, 01:30 → 04:12, cerca de 40 minutos de jogo._

> **Pergunta de design:** dá para fazer um capítulo de "administrar energia" que seja **investigação**, e não planilha? Resposta proposta: a energia vira **evidência**. Tem uma carga que não está em lugar nenhum, e o jogador precisa provar onde ela está, para que serve e decidir se a corta.

## 1. Situação

- **Mara está dentro da RK-7.** Nos desfechos Travessia e Rota longa, ela chegou na véspera. Em Ferida e Silêncio, ela bateu na porta blindada ao amanhecer, machucada e calada sobre a noite.
- **Confiança inicial:** é a confiança final do capítulo 1. Em Ferida e Silêncio, começa em −10.
- **O que acontece:** às 01:30, o amperímetro do gerador marca **1 U a mais** do que a soma das cargas ligadas. A diferença cresce: 2 U às 02:20 e 3 U às 03:10. Às 03:50 ela chega a 4 U, e aí a estação não cabe mais em si mesma.
- **Pressão humana:** um segundo sobrevivente, **Teo**, transmite do hospital central em 151,10 MHz às 02:00, 02:40 e 03:20. Para ouvir é preciso o transmissor (3 U). Ninguém mais sabe da existência dele.

## 2. Mecânicas novas

### 2.1 Registrador de carga (perícia)

Um registrador gráfico em papel, no monitor da sala de Energia, desenha a corrente dos **três alimentadores** da estação na última hora:

| Alimentador | O que alimenta | Disjuntor |
|---|---|---|
| **A**, estação | Luz, ventilação, transmissor, quadro, deck | No painel |
| **B**, enlace da cidade | Câmeras, sensores, relés de campo | No painel |
| **K**, sem rótulo | Nada que esteja no mapa | **Não existe no painel** |

- **O que o jogador vê:** o desenho mostra que a carga fantasma está em K. Mostra também que ela **pulsa a cada 40 s**, junto com a atualização da CAM-03 (a câmera que mostra o futuro). Mas isso só aparece se o jogador tiver um ponto de comparação.
- **O dado também mente:** o próprio registrador está ligado em A. Se A cair (disjuntor), o registro fica com um buraco.

### 2.2 Experimento a dois (Mara como agente)

Pelo interfone do rádio, o jogador pede tarefas à Mara. Ela vai até o lugar e executa: anda de verdade pela estação, leva tempo e pode errar.

| Tarefa | Onde | Tempo | Pode falhar se... |
|---|---|---|---|
| Desligar ou religar o alimentador B | Sala de Energia | 40 s | Ela está sonolenta (ar ruim) |
| Rearmar o disjuntor geral | Sala de Energia | 40 s | — |
| Ler o amperímetro em voz alta | Sala de Energia | 30 s | Confiança < 30: ela diz "faça você" |
| Seguir o cabo K com a lanterna | Corredor → Arquivo | 90 s | — (ela acha a porta lacrada) |
| Segurar a porta do Arquivo enquanto o robô passa | Arquivo | contínuo | Ela fica presa ali |

**O experimento central:**
1. O jogador olha a CAM-03 e o registrador na Sala de Rádio.
2. Pede à Mara para desligar o alimentador B.
3. Se a carga fantasma **continua pulsando com a CAM-03 apagada**, a câmera não é a causa: é K que **alimenta** a CAM-03.

Sozinho, o jogador não consegue ver as duas coisas ao mesmo tempo. Com a Mara, consegue, se ela confiar nele e estiver acordada.

### 2.3 Ar ruim

- A ventilação desligada por muito tempo faz o CO₂ subir: até 15 min, o efeito é nenhum; de 15 a 25 min, Mara fica sonolenta (tarefas atrasam e podem falhar); acima de 25 min, ela adormece e não atende o interfone até a ventilação voltar por 10 min.
- **Por quê:** tira a ventilação da lista de "coisas que posso desligar à vontade" e liga a energia ao bem-estar de uma pessoa, não a uma barra de HP.

## 3. Sinais do capítulo

| ID | Fonte | Afirma | Como se obtém |
|---|---|---|---|
| K1 | Amperímetro do gerador | carga total = soma + X | Ler o painel de energia |
| K2 | Registrador de carga | X está no alimentador K | Ler o registrador por 1 min |
| K3 | Registrador + CAM-03 | os pulsos de K coincidem com a CAM-03 | Analisar o conflito K1 × soma das cargas |
| K4 | Etiqueta da calha de cabos | "LINHA K — NÃO DESLIGAR — ord. 49/K" | Mara segue o cabo, ou o jogador com a lanterna |
| K5 | Porta lacrada atrás das estantes do Arquivo | sala não consta na planta da RK-7 | Mara ou o jogador |
| K6 | Câmera do robô em Sala K, pelo duto do túnel | rack "RETRANSMISSOR K" ligado, com fita em loop gravando o rádio da estação | Robô |
| K7 | Fita do loop | a voz do operador, datada **D5 04:12** | Deck do Arquivo |
| K8 | Experimento a dois | K continua pulsando sem o alimentador B | Mara desliga B enquanto o jogador observa |

## 4. Decisão final (até 04:12)

| Escolha | Exige | Consequência imediata | Carrega para o capítulo 3 |
|---|---|---|---|
| **Cortar K** | Robô em Sala K, puxando o fusível (ou Mara, se a porta for aberta) | A carga fantasma some. **A CAM-03 morre.** O Eco às 04:12 vem mais forte. | Sem o canal do futuro; a estação fica "limpa" |
| **Isolar K** | Saber que K não passa pelo gerador (K8) e passar a estação para o alimentador B | Mantém o canal do futuro. Ventilação e câmeras em rodízio até 04:12. | O canal do futuro continua |
| **Ignorar** | Nada | Às 03:50, o disjuntor desarma no meio da 3ª transmissão de Teo | Teo perdido |
| **Armadilha: desligar o gerador para "zerar"** | Mara ou o jogador na sala de Energia | A carga fantasma **continua** (K não vem do gerador), e a estação fica 5 min no escuro | Confiança −15 ("você não sabe o que está fazendo") |

**Teo:** ouvir as três transmissões dá ao capítulo 3 a localização do hospital (nova câmera).

## 5. Por que não é FNAF

- **Nada ataca.** O medo vem de: o registrador desenhar um pulso que acompanha uma câmera que mostra o futuro; uma porta que não está na planta; a voz do jogador numa fita datada de amanhã.
- **A estação é explorada.** Ela cresce: aparece uma sala que não existia.
- **A energia é evidência**, não sobrevivência.

## 6. O que o capítulo reaproveita e o que é novo

- **Reaproveita:** a estação inteira, o robô e o túnel, o deck de fita, o Quadro de Sinais com deduções, os comandos de campo.
- **Novo em código:**
  - alimentadores e carga fantasma (`PowerGrid`);
  - histórico de carga (registrador);
  - tarefas da Mara (`MaraAgent` dentro da estação);
  - CO₂;
  - Teo como emissora;
  - Sala K (extensão do túnel).
- **Novo em arte:**
  - Sala K: rack retransmissor, fita em loop e a porta lacrada atrás das estantes;
  - Teo é só voz (rádio), sem modelo.
  - Na fase de arte: rack e porta lacrada pelo Meshy (~80 créditos, depois de 11/11). Até lá, peças CC0.

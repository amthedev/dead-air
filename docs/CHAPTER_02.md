# CAPÍTULO 2 — Energia Fantasma

_Foco (DEAD_AIR §4): gerenciamento e engenharia. Dia 4, 01:30 → 04:12, cerca de 40 minutos de jogo._

> **Pergunta de design:** dá para fazer um capítulo de "administrar energia" que seja **investigação**, e não planilha? Resposta proposta: a energia vira **evidência**. Tem uma carga que não está em lugar nenhum, e o jogador precisa provar onde ela está, para que serve e decidir se a corta.

## 1. Situação

- **Hellem está dentro da RK-7.** Nos desfechos Travessia e Rota longa, ela chegou na véspera. Em Ferida e Silêncio, ela bateu na porta blindada ao amanhecer, machucada e calada sobre a noite.
- **Confiança inicial:** é a confiança final do capítulo 1. Em Ferida e Silêncio, começa em −10.
- **O que acontece:** às 01:30, o amperímetro do gerador marca **1 U a mais** do que a soma das cargas ligadas. A diferença cresce: 2 U às 02:20 e 3 U às 03:10. Às 03:50 ela chega a 4 U, e aí a estação não cabe mais em si mesma.
- **Pressão humana:** um segundo sobrevivente, **Teo**, transmite do hospital central em 151,10 MHz às 02:00, 02:40 e 03:20. Para ouvir é preciso o transmissor (3 U). Ninguém mais sabe da existência dele.

## 2. Mecânicas novas

### 2.1 Registrador de carga (perícia)

Um registrador de carga, num monitor da **Sala de Rádio** (ao lado do rádio), desenha a corrente dos **três alimentadores** da estação nos últimos 40 minutos:

| Alimentador | O que alimenta | Disjuntor |
|---|---|---|
| **A**, estação | Luz, ventilação, transmissor, quadro, deck | No painel |
| **B**, enlace da cidade | Câmeras, sensores, relés de campo | No painel |
| **K**, sem rótulo | Nada que esteja no mapa | **Não existe no painel** |

- **O que o jogador vê:** o desenho mostra que a carga fantasma está em K. Mostra também que ela **pulsa a cada 40 s**, junto com a atualização da CAM-03 (a câmera que mostra o futuro): a imagem da CAM-03 fica congelada e só pula de quadro nesses pulsos.
- **Religador do B:** o alimentador B tem religador automático. Desligado à mão no painel, ele religa sozinho em 6 s. Só fica aberto se alguém **segurar a alavanca** na sala de Energia.
- **O dado também mente:** o próprio registrador está ligado em A. Se A cair (disjuntor), o registro fica com um buraco.

### 2.2 Experimento a dois (Hellem como agente)

Pelo interfone, pelo rádio portátil [V] ou falando com ela de perto [E], o jogador pede tarefas à Hellem. Ela anda de verdade pela estação, leva tempo e pode errar. **Os pedidos só aparecem depois que o jogador descobre o motivo deles** (Allan, 15/10: oferecidos desde o início, eles resolviam a noite sozinhos):

| Tarefa | Aparece quando | Tempo | O que ela faz |
|---|---|---|---|
| Ir até a alavanca do B e esperar | K1 ou K2 (você viu a carga a mais) | 40 s | Fica na alavanca, esperando o seu "agora" |
| **Agora! Abre o B** | Ela está na alavanca | 1 s | Segura o B aberto **20 s** (a alavanca é pesada) e solta |
| Religar o alimentador B | B aberto | 40 s | — |
| Rearmar o disjuntor geral | Disjuntor desarmado | 40 s | — |
| Seguir o cabo sem rótulo | K2 (o registrador mostrou a 3ª pena) | 90 s | Segue até o arquivo e **conta o que viu sem concluir**: a etiqueta (K4) e a porta (K5) só entram no quadro quando **você** vai olhar. Confiança < 30: "faça você" |

O amperímetro, o jogador lê sozinho no painel de energia (K1).

**O experimento central (K8):** a CAM-03 só pula de quadro nos pulsos de K, a cada 40 s. Ela segura o B só 20 s: se o "agora" vier na hora errada, o pulso cai fora e o teste não prova nada ("não aguento, soltei"). O jogador olha o registrador, espera o pulso se aproximar e dá o "agora". Com um pulso de K dentro do B aberto e a CAM-03 no ar, K8 é provado.

### 2.3 Ar ruim

- A ventilação desligada por muito tempo faz o CO₂ subir: até 15 min, o efeito é nenhum; de 15 a 25 min, Hellem fica sonolenta (tarefas levam o dobro do tempo e ela anda arrastada); acima de 25 min, ela cochila em pé e não atende o interfone. Com a ventilação de volta, o ar limpa no mesmo ritmo em que piorou.
- O painel de energia mostra o CO₂ em ppm.
- **Por quê:** tira a ventilação da lista de "coisas que posso desligar à vontade" e liga a energia ao bem-estar de uma pessoa, não a uma barra de HP.

## 3. Sinais do capítulo

| ID | Fonte | Afirma | Como se obtém |
|---|---|---|---|
| K1 | Amperímetro do gerador | carga total = soma + X | Ler o painel de energia |
| K2 | Registrador de carga | X está no alimentador K | Ver no registrador um salto da 3ª pena (ou 12 s reais lendo o papel, somados, quando um salto já está desenhado), com o papel mostrando "OBSERVANDO A PENA 3" e a contagem (14/10) |
| K3 | Registrador + CAM-03 | os pulsos de K coincidem com a CAM-03 | Analisar o conflito K1 × soma das cargas |
| K4 | Etiqueta da calha de cabos | "LINHA K — NÃO DESLIGAR — ord. 49/K" | Hellem segue o cabo, ou o jogador com a lanterna |
| K5 | Porta lacrada atrás das estantes do Arquivo | sala não consta na planta da RK-7 | Hellem ou o jogador |
| K6 | Câmera do robô em Sala K, pelo duto do túnel | rack "RETRANSMISSOR K" ligado, com fita em loop gravando o rádio da estação | Robô |
| K7 | Fita do loop | a voz do operador, datada **D5 04:12** | Deck do Arquivo |
| K8 | Experimento a dois | com o alimentador B aberto, a CAM-03 continua no ar | Hellem segura B aberto enquanto o jogador observa |

## 4. Decisão final (até 04:12)

| Escolha | Exige | Consequência imediata | Carrega para o capítulo 3 |
|---|---|---|---|
| **Cortar K** | Robô em Sala K, puxando o fusível (ou Hellem, se a porta for aberta) | A carga fantasma some. **A CAM-03 morre.** O Eco às 04:12 vem mais forte. **Na noite 4 o rack da Sala K está morto: o robô fica numa ligação bem mais fraca (0,5 em vez de 0,82) até a antena descer pelo poço da K-49.** | Sem o canal do futuro; a estação fica "limpa" |
| **Isolar K** | Saber que K não passa pelo gerador (K8): **a chave S-49 só aparece no painel depois do experimento** (13/10) | Mantém o canal do futuro. Ventilação e câmeras em rodízio até 04:12. | O canal do futuro continua |
| **Ignorar** | Nada | A cada degrau da carga fantasma (02:20, 03:10, 03:50) o disjuntor desarma se o jogador não cortar consumo. Para manter rádio e ar, ele vai desligando câmeras e luz | Teo perdido se o rádio cair nas transmissões |
| **Armadilha: desligar o gerador para "zerar"** | Hellem ou o jogador na sala de Energia | A carga fantasma **continua** (K não vem do gerador), e a estação fica 5 min no escuro | Confiança −15 ("você não sabe o que está fazendo") |

**Teo:** ouvir as três transmissões dá ao capítulo 3 a localização do hospital (nova câmera).

## 4.1 Onde fica cada coisa (implementado)

| Coisa | Lugar |
|---|---|
| Registrador de carga (K2; com o B aberto, aponta a CAM-03 para o K8) | Sala de Rádio, parede norte, à esquerda do rádio |
| Amperímetro do gerador (K1), alimentadores A/B, gerador, chave S-49 | Painel da sala de Energia (S-49 aparece depois da etiqueta K4 ou do rack K6) |
| Planta elétrica de 1971 (K0) | Mesa do Arquivo |
| Etiqueta da linha K (K4) | Cabo no teto do corredor, entre a Energia e o Arquivo |
| Porta lacrada K-49 (K5) | Parede oeste do Arquivo, atrás da última estante (a estante desliza quando a porta é achada) |
| Sala K (K6, fusível) | Túnel do robô: duto na parede oeste, a 12 m da escotilha |
| Fita da linha K (K7) | Deck do Arquivo, depois que o robô liga a linha de monitoração no rack |
| Teo | Rádio, 151,10 MHz, às 02:00, 02:40 e 03:20 (o log mostra "portadora perto de 151 MHz") |
| Hellem | Anda de verdade até a tarefa; fica na Energia segurando o B |

## 5. Por que não é FNAF

- **Nada ataca.** O medo vem de: o registrador desenhar um pulso que acompanha uma câmera que mostra o futuro; uma porta que não está na planta; a voz do jogador numa fita datada de amanhã.
- **A estação é explorada.** Ela cresce: aparece uma sala que não existia.
- **A energia é evidência**, não sobrevivência.

## 6. O que o capítulo reaproveita e o que é novo

- **Reaproveita:** a estação inteira, o robô e o túnel, o deck de fita, o Quadro de Sinais com deduções, os comandos de campo.
- **Novo em código:**
  - alimentadores e carga fantasma (`PowerGrid`);
  - histórico de carga (registrador);
  - tarefas da Hellem (`HellemAgent` dentro da estação);
  - CO₂;
  - Teo como emissora;
  - Sala K (extensão do túnel).
- **Novo em arte:**
  - Sala K: rack retransmissor, fita em loop e a porta lacrada atrás das estantes;
  - Teo é só voz (rádio), sem modelo.
  - Na fase de arte: rack e porta lacrada pelo Meshy (~80 créditos, depois de 11/11). Até lá, peças CC0.

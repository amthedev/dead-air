# CAPÍTULO 4 — Fora de Alcance

_Foco (DEAD_AIR §4): exploração 3D e navegação. Dia 6, 02:50 → 04:12, cerca de 40 minutos de jogo._

> **Pergunta de design:** dá para fazer uma exploração com o robô em que o difícil não é dirigir, e sim **planejar**: onde deixar cada repetidor, quanta bateria gastar, em qual mapa acreditar? Resposta proposta: a Linha K é uma galeria blindada sob a cidade. O sinal do robô morre em poucas dezenas de metros, e ele leva só três repetidores. A planta da galeria está errada. No fim dela está o laboratório 49/K, e o que se vê lá muda a Hellem.

## 1. Situação

- **Hellem está na RK-7**, com a confiança que sobrou do capítulo 3.
- **A Linha K desce.** Da Sala K (capítulo 2), uma rampa desce 3 m até a galeria do cabo K, que corre por baixo da cidade até o **laboratório 49/K**.
- **Objetivo visível:** chegar ao laboratório e trazer de volta o que estiver lá antes das **04:12**. A onda do Eco corre pela Linha K e apaga tudo que estiver ligado nela: o robô, se ainda estiver na galeria, fica lá para sempre.
- **A planta.** Na pasta da ordem 49/K (a gaveta do turno 214, se o jogador a abriu no cap. 3, ou o rack da Sala K) há uma planta da galeria de 2048. Ela mostra o caminho para o laboratório **pelo sul**, mas esse túnel desabou. O caminho real é uma galeria a oeste que não está na planta.
- **Teo:**
  - se o grupo dele chegou ao metrô no capítulo 3 (Aurora ou Viaduto), ele chama às 03:05 da plataforma. No fim da plataforma há uma grade com cabos marcados K, e a galeria passa por ali;
  - se ficaram no hospital, ele só dá notícias;
  - se se perderam, 151,10 é estática.

## 2. Mecânicas novas

### 2.1 Rede de repetidores

- **O sinal na galeria**, vindo de um repetidor ou da base:
  - cai com a distância **ao longo dos túneis**: alcance de ~90 m;
  - cada curva no caminho come uma parte (−0,12 por curva).
- **A base** é o rack da Sala K, com qualidade 0,82.
- **O robô leva 3 repetidores:**
  - **G** larga um repetidor onde o robô está e, perto de um, recolhe;
  - um repetidor só funciona ligado a outro, ou à base, com sinal de pelo menos 0,25;
  - ele nunca transmite melhor do que recebe: a qualidade passa adiante pela corrente e só diminui.
- **Sinal abaixo de 0,05:** o robô para e volta sozinho pelo próprio rastro até reencontrar sinal.
- **Para transmitir o vídeo do laboratório** o sinal precisa ficar em **0,35 ou mais** durante a reprodução.
- **Com a antena da Hellem** (§2.4), a base desce até o pé da rampa com qualidade 0,95. Isso vale mais ou menos um repetidor a mais.

### 2.2 Bateria

- **Na galeria, o robô gasta 1,6×**: é frio e molhado. O farol soma metade disso.
- **Começa com 80%.** Ida e volta com farol, sem desvio, gasta quase tudo. Entrar no túnel desabado custa caro.
- **Recarga:** as **células K** (o banco de baterias da Linha K, num ramal a oeste) recarregam o robô. Mas puxar energia de K alimenta o ENSAIO: **o Eco vem 6 minutos antes** (04:06).

### 2.3 Mapa incompleto

- **No canto da tela do robô, um mapa:**
  - a planta de 2048 em tracejado;
  - o que o robô já percorreu em linha cheia;
  - os repetidores com o alcance de cada um.
- **O que a exploração revela:**
  - o túnel sul termina em entulho (X1: o caminho da planta está bloqueado);
  - a galeria oeste não está na planta (X2);
  - a grade do metrô (X3).
- **No Quadro de Sinais**, a planta (P1) e o que o robô viu brigam sobre o caminho até o laboratório.

### 2.4 Hellem (interfone)

| Tarefa | Onde | Tempo | O que acontece |
|---|---|---|---|
| Abrir a porta K-49 com o maçarico | Arquivo | 3 min | A porta soldada abre para o poço do cabo K. **Uma lasca corta o rosto dela: a cicatriz na face esquerda, a mesma da outra Hellem na CAM-04.** |
| Descer a antena pelo poço da K-49 | Arquivo | 90 s | A base do sinal desce até o pé da rampa (0,95) |
| Ouvir a verdade | Sala de Rádio | 20 s | O jogador conta o que já sabe: a fita com a própria voz, a gaveta do turno 214. Confiança +10 (uma vez). |

### 2.5 O laboratório 49/K

- **Console RK-7** (L1): um segundo console igual ao da estação, ligado.
  - Tela: "TURNO 214 · OPERADOR {nome} · ÚLTIMO ACESSO D6 02:31".
  - Alguém o usou há meia hora.
- **Projetor** (L2): o vídeo de apresentação do projeto ENSAIO, ordem 49/K, que termina em "Responsável técnico: {nome}".
  - A reprodução leva 2 min.
  - Só chega à estação se a corrente de repetidores segurar 0,35. Com o deck de fita ligado, a estação grava.
- **Fita-mestra:** o robô pode pegar a fita e trazê-la de volta. Na estação, ela toca no deck do Arquivo e dá L2 também.
- **A Hellem ouve o vídeo pelo interfone** (o áudio do robô é ligado à estação):
  - **com confiança 60 ou mais**, ela fica e conta: foi ela quem desligou o alimentador do laboratório em D1, às 23:47 (H1);
  - **abaixo de 60**, ela vai embora pela porta blindada ("Você construiu isso, e me deixou atravessar aquela ponte.").

## 3. Sinais do capítulo

| ID | Fonte | Afirma | Como se obtém |
|---|---|---|---|
| P1 | Planta da galeria K (2048) | caminho do laboratório: pelo sul | No início |
| X1 | Câmera do robô | caminho pelo sul: bloqueado | Robô chega ao desabamento |
| X2 | Câmera do robô | caminho do laboratório: pelo oeste | Robô entra na galeria oeste |
| X3 | Câmera do robô | a galeria passa pela grade do metrô Aurora | Robô chega à grade |
| L1 | Câmera do robô | console RK-7 no laboratório, usado há 30 min | Robô no console |
| L2 | Vídeo do laboratório | responsável técnico do projeto: {nome} | Transmissão (≥ 0,35) ou fita-mestra no deck |
| H1 | Hellem | ela desligou o alimentador do laboratório em D1 | Confiança ≥ 60 quando ela ouve L2 |

## 4. Desfechos (às 04:12, ou 04:06 se as células K foram usadas)

| Desfecho | Como | Carrega para o capítulo 5 |
|---|---|---|
| **A fita** | A fita-mestra chegou à estação | Prova física do laboratório; robô inteiro |
| **Gravado** | O vídeo foi gravado na estação pela corrente | Prova gravada; robô pode ter ficado |
| **Visto** | O vídeo chegou, mas o deck estava desligado | Só a lembrança; sem prova |
| **Cego** | O robô chegou ao laboratório, mas nada voltou | Robô perdido na Linha K |
| **Fora de alcance** | Não chegou ao laboratório | — |

**Outras coisas que carregam:**
- a Hellem ficou e confessou, ou foi embora;
- a cicatriz;
- o robô vivo ou perdido;
- se as células K foram usadas (o ENSAIO se alimentou).

## 4.1 Onde fica cada coisa

| Coisa | Lugar |
|---|---|
| Rampa para a galeria K | Parede sul da Sala K (túnel do robô) |
| Células K | Ramal oeste, na 1ª junção |
| Trecho alagado | Entre a 1ª e a 2ª junção (mais lento) |
| Desabamento (fim do caminho da planta) | Túnel sul, depois da 2ª junção |
| Grade do metrô Aurora (Teo) | Ramal leste da 2ª junção |
| Galeria oeste (fora da planta) | Da 2ª junção para oeste, depois sul e leste |
| Laboratório 49/K | Fim da galeria oeste |
| Porta K-49 | Arquivo, parede oeste (capítulo 2) |
| Mapa, repetidores, bateria | Console do robô (Oficina) |

## 5. Por que não é FNAF

- **O robô é o jogador lá embaixo.** O medo vem do sinal sumindo, da bateria caindo e de uma galeria que não está na planta.
- **A revelação vem de um documento**, não de um susto: o seu nome num vídeo de apresentação.
- **A consequência é humana:** a Hellem fica ou vai embora conforme a confiança construída nos capítulos anteriores.

## 6. O que o capítulo reaproveita e o que é novo

- **Reaproveita:**
  - o robô;
  - o túnel e a Sala K;
  - as tarefas da Hellem;
  - a porta K-49;
  - o deck de fita;
  - o Quadro de Sinais;
  - o Teo.
- **Novo em código:**
  - `KNetwork`: o grafo da galeria, com distância e curvas pelo túnel, a corrente de repetidores e o sinal;
  - a posição do robô na simulação (`robot.at`);
  - zona K (gasto 1,6×);
  - células K;
  - eventos por nó;
  - galeria construída a partir do grafo (`LineKSet`);
  - minimapa no console do robô;
  - repetidores físicos;
  - porta K-49 abrindo;
  - a cicatriz;
  - a Hellem indo embora.
- **Novo em arte (só código):** a galeria (blocos e materiais CC0), as células, o desabamento, a grade do metrô e o laboratório, com o console RK-7 reaproveitando o modelo do rádio da estação.

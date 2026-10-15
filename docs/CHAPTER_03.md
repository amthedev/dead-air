# CAPÍTULO 3 — A Cidade Impossível

_Foco (DEAD_AIR §4): dedução e reconstrução de eventos. Dia 5, 02:20 → 04:12, cerca de 45 minutos de jogo._

> **Pergunta de design:** dá para fazer o jogador reconstruir um acontecimento pela causa e efeito, e não pelo relógio, e fazer essa reconstrução decidir a vida de onze pessoas? Resposta proposta: a câmera do hospital mostra a mesma rua em duas versões que se alternam. Uma é a rua de agora. A outra é **o ensaio desta noite**, gravado numa volta anterior, chegando em pedaços e com carimbos sem sentido. Montada na ordem certa, ela conta o que vai acontecer se o grupo seguir o plano.

## 1. Situação

- **Hellem está dentro da RK-7**, como no capítulo 2. A confiança dela é a do fim do capítulo 2.
- **Teo e mais dez pessoas** estão no subsolo do **Hospital Central**. Eles já decidiram sair hoje. O plano:
  - às **03:30**, sair pela **Rua Aurora**;
  - atravessar a barricada pelo **bonde 12**, parado no único vão, forçando as portas;
  - descer as escadas da **Estação Aurora** do metrô, no fim da rua (debaixo da terra, o Eco não alcança).
- **A rede de tração voltou sozinha.** Às 02:44, a subestação **SE-07** religa sem comando e põe 600 V no fio do bonde. Ninguém na cidade tem motivo para isso. É o ENSAIO preparando o palco.
- **O que acontece se ninguém intervier:** às 03:33 o grupo força a porta do bonde energizado. O arco põe fogo no bonde, o alarme de fumaça fecha a grade da Estação Aurora e o grupo volta correndo para o hospital, ferido e menor. É exatamente o que a outra versão da câmera mostra.
- **Teo é conhecido?**
  - Se o jogador ouviu o Teo no capítulo 2, a câmera do hospital (CAM-04) já está ligada no relé R6 desde o início.
  - Se não ouviu, ela só acorda quando o Teo chama, às 02:26, e diz onde está.

## 2. Mecânicas novas

### 2.1 A rua em duas versões (CAM-04)

A CAM-04 (Hospital Central, olhando a Rua Aurora até a estação do metrô) **pula entre duas versões** da mesma rua, a cada poucos segundos:

| Versão | O que mostra | Carimbo |
|---|---|---|
| **Agora** | Bonde 12 inteiro no vão da barricada, rua vazia, grade do metrô aberta; luzes do bonde acesas depois das 02:44 | Hora real |
| **A outra** | Um de quatro quadros, em ordem embaralhada | Embaralhado: 02:41, 02:58, 03:12, 03:33 |

Os quatro quadros da outra versão, na ordem em que acontecem (o jogador não sabe):

| ID | Quadro | Carimbo no quadro |
|---|---|---|
| R2 | O grupo no bonde; dois homens forçam a porta com uma barra; o pantógrafo encosta no fio | 03:33 |
| R3 | Clarão azul no teto do bonde; as pessoas recuam | 02:58 |
| R4 | O bonde em chamas; a grade do metrô, no fim da rua, fechada | 03:12 |
| R5 | A carcaça queimada e fumaça; uma mulher passa sozinha rumo ao hospital: o casaco da Hellem, o andar da Hellem, uma cicatriz no rosto | 02:41 |

- **Capturar:** olhar a CAM-04 por 2 s enquanto um quadro está na tela registra esse quadro como sinal. Também sai uma cópia impressa para a parede da linha do tempo.
- **O carimbo de R2 (03:33) é o único que bate com alguma coisa:** com o plano do Teo, que é sair às 03:30. Um jogador atento percebe isso sozinho, e o jogo não aponta.
- **Quando a outra versão some:**
  - **diverge:** o grupo atravessa sem o arco, e a CAM-04 passa a mostrar só a rua de agora;
  - **acontece de verdade:** o arco acontece, as duas versões viram a mesma, e a câmera para de alternar.

### 2.2 Linha do tempo (parede da Sala de Rádio)

A mecânica central, numa parede de papel na Sala de Rádio (parede sul, à direita da porta):

- **Duas cordas:**
  - **ESTA NOITE**, onde cada clipe novo entra pelo carimbo enquanto o jogador não mexeu na parede; depois do primeiro movimento (ou da primeira conferência), entra no fim da corda, para não deslocar nada do que já está preso;
  - **NÃO CABE NESTA NOITE**.
- **Cada clipe** é uma folha impressa com a imagem, o ID, a fonte e o carimbo. Com ◀ ▶ o jogador muda a ordem; com ⇅ troca de corda.
- **CONFERIR** custa **2 minutos** de jogo, o tempo de rebobinar e comparar. Se uma chamada começa nesses 2 minutos, o resultado avisa, e o rádio continua chamando; sintonizado, a chamada perdida chega. O resultado é:
  - **"A montagem fecha"**, que gera as deduções;
  - ou **"Não fecha: N peças fora do lugar"**, sem dizer quais.
- **O que conta como certo:**
  - cada clipe na corda da versão dele;
  - em cada corda, toda causa antes do seu efeito.
- **Ligações de causa e efeito:**
  - R2 → R3 → R4 → R5;
  - A1 (SE-07 religou) → A2 (Teo: as luzes do bonde acenderam).
- **Deduções:**

| ID | Exige (montagem fechando) | Diz |
|---|---|---|
| T1 | R2, R3, R4 em ordem na corda de baixo | Na outra versão, forçar a porta do bonde energizado dá um arco; o bonde pega fogo e a grade do metrô fecha. |
| T2 | T1 + R5 depois de R4 | A mulher da outra versão anda como a Hellem e usa o casaco dela, mas tem uma cicatriz que ela não tem. |
| T3 | Todos os clipes da rua no lugar | A CAM-04 mistura a Rua Aurora desta noite com outra versão da mesma noite. |

**Por que não é planilha:**
- O jogador lê imagens e decide o que causa o quê.
- O relógio mente, e a conclusão aponta o que fazer: tirar o fio do caminho, ou o grupo do fio.

### 2.3 Teo como agente

O grupo do Teo anda pela cidade como a Hellem andava no capítulo 1 (rotas com trechos, requisitos e perigos). O jogador fala com ele no rádio, em **151,10 MHz**.

| Plano | O que exige | Tempo | Resultado |
|---|---|---|---|
| **Aurora** (plano deles) | Nada | 9 min | Com a SE-07 ligada, o arco: incêndio. Com a SE-07 desligada: chegam. |
| **Viaduto** (pátio de ambulâncias) | Convencer o Teo (T1) | 19 min (17 a céu aberto) | Portão do pátio aberto pela estação (relé) ou arrombado (+8 min) |
| **Esperar meu sinal** | Nada | — | Seguram até 03:50; depois saem pelo plano combinado de qualquer jeito |
| **Ficar no subsolo** | Convencer o Teo (T1) | — | Passam o Eco no subsolo, mas continuam presos |

- **Teo só sai depois das 03:20** ("A Ana ainda está no soro"). Antes disso, "saiam agora" é recusado, e mandar o grupo antes de a linha voltar não é uma saída.
- **Teo não aceita "confie em mim"** ("Onze pessoas. Preciso de mais que a sua palavra.").
- **Ele contesta prova solta:**
  - um quadro da outra versão sozinho não basta ("A câmera também mostra o bonde inteiro. Em qual eu acredito?");
  - a linha viva também não ("Então é só não encostar no fio.").
- Só a montagem (T1) o convence a mudar de rota.

### 2.4 Relés de campo

Na Sala de Rádio, os comandos de campo ganham três relés:

| Relé | Carga | O que faz |
|---|---|---|
| SE-07 | 2 U por 60 s | Desarma a subestação 07. Se for a da Rua Aurora, o fio fica morto. **O ENSAIO a religa 10 min depois** (como às 02:44), até o grupo passar do bonde: o desarme precisa ser na hora em que eles chegam (o Teo sai às 03:30; R2, na montagem, é 03:33). Os comandos de campo mostram a hora em que ela religou. |
| SE-03 | 2 U por 60 s | Desarma a subestação 03 (Linha Norte, sem efeito hoje) |
| Portão do pátio (hospital) | 1 U por 60 s | Abre o portão de ambulâncias |

- **A estação começa com 1 U livre.** Para mandar um pulso de 2 U, o jogador precisa cortar alguma coisa: uma câmera, o registrador ou a luz.
- **Qual SE alimenta a Rua Aurora** está na planta da tração, no Arquivo (A0).

### 2.5 Hellem

| Tarefa (interfone) | Onde | Tempo | O que acontece |
|---|---|---|---|
| Procurar a planta da tração | Arquivo (arquivo de aço) | 60 s | Acha a planta (A0: SE-07 = linha 12, Rua Aurora) **e força a gaveta de baixo**: centenas de anotações de turno iguais, todas assinadas pelo jogador, numeradas até 213 (G214). |
| Olhar a CAM-04 | Sala de Rádio, banco de câmeras | 30 s | Só depois de R5. Ela reconhece o próprio casaco e o próprio jeito de andar. "Eu não tenho essa cicatriz." |

O ar ruim (CO₂) continua como no capítulo 2.

## 3. Sinais do capítulo

| ID | Fonte | Afirma | Como se obtém |
|---|---|---|---|
| A0 | Planta da tração (1998) | SE-07 alimenta a linha 12 (R. Aurora); a grade da Estação Aurora fecha com alarme de fumaça | Arquivo de aço (gaveta de cima) ou Hellem |
| A1 | Registro dos relés | SE-07 religou sozinha, 600 V | Automático às 02:44 (aparece nos comandos de campo) |
| A2 | Teo | As luzes do bonde acenderam sozinhas | Rádio em 151,10 às 02:52 |
| A3 | Teo | Estão no subsolo; vão sair às 03:30 pelo bonde | Atender o Teo |
| R1 | CAM-04 (agora) | Bonde inteiro, grade aberta | Olhar a CAM-04 na versão de agora |
| R2–R5 | CAM-04 (a outra) | Ver §2.1 | Olhar a CAM-04 na outra versão |
| T1–T3 | Montagem | Ver §2.2 | Linha do tempo |
| G214 | Gaveta do Arquivo | 213 anotações de turno, iguais, assinadas pelo jogador | Hellem força a gaveta |

Os quadros brigam no Quadro de Sinais:
- bonde intacto × em chamas × queimado;
- grade aberta × fechada;
- grupo no subsolo × no bonde.

**ANALISAR** não resolve. A nota manda montar a linha do tempo da Rua Aurora.

## 4. Desfechos (às 04:12)

| Desfecho | Como | Carrega para o capítulo 4 |
|---|---|---|
| **Aurora** | O grupo atravessa o bonde com a SE-07 desligada e desce a Estação Aurora | 11 a salvo no metrô; Teo confia no operador |
| **Viaduto** | O grupo dá a volta pelo pátio e pelo viaduto e desce antes do Eco | 11 a salvo, exaustos |
| **Ficaram** | Convencidos a ficar no subsolo | Vivos, mas presos no hospital |
| **Incêndio** | O arco aconteceu (o ensaio se repetiu) | O grupo volta ao hospital ferido; dois não voltam |
| **Perdidos** | O Eco os pegou na rua (saíram tarde) | Silêncio em 151,10 |

**Outras coisas que carregam:** a gaveta do turno 214 (final oculto, HISTORIA §5), T3 (o jogador entendeu as duas versões) e se a Hellem viu a "outra Hellem".

## 4.1 Onde fica cada coisa

| Coisa | Lugar |
|---|---|
| CAM-04 (Hospital Central / R. Aurora) | Banco de câmeras, tela da esquerda (no lugar da CAM-01, já resolvida) |
| Linha do tempo (parede de papel) | Sala de Rádio, parede sul, à direita da porta |
| Teo | Rádio, 151,10 MHz (o cartão de frequências ganha "151,10 — TEO / HOSP." se ele foi ouvido no cap. 2) |
| Relés SE-07, SE-03, portão do pátio | Comandos de campo (Sala de Rádio) |
| Arquivo de aço (planta da tração; gaveta do turno 214) | Arquivo, junto à parede sul |
| Hellem | Em casa, perto da mesa do mapa; vai ao Arquivo ou ao banco de câmeras |

## 5. Por que não é FNAF

- **Nada ataca.** O medo vem de:
  - um bonde que queima e desqueima na mesma câmera;
  - a outra Hellem com uma cicatriz;
  - uma gaveta com 213 turnos assinados por você.
- **A câmera não é para vigiar, é para ler.** O jogador monta o que viu, e é a montagem que decide.
- **A tensão vem da consequência.** Se você não fizer nada, a câmera já mostrou o que vai acontecer.

## 6. O que o capítulo reaproveita e o que é novo

- **Reaproveita:**
  - a estação;
  - Hellem e as tarefas pelo interfone;
  - o motor de rotas (agora também para o grupo do Teo);
  - o Quadro de Sinais;
  - os comandos de campo;
  - os pulsos de relé do capítulo 1;
  - a CAM-03 da Linha Norte, viva só se K não foi cortada.
- **Novo em código:**
  - `Timeline`: montagem, conferência e deduções;
  - grupo do Teo como agente, com persuasão própria;
  - quadros da CAM-04 escolhidos pela simulação;
  - lista de câmeras e de relés por capítulo;
  - parede da linha do tempo com cópias impressas dos quadros;
  - arquivo de aço;
  - cenário da Rua Aurora (`AuroraStreet`).
- **Novo em arte (só código, sem Meshy):**
  - Rua Aurora com fachadas CC0, barricada CC0, postes do Meshy já pagos e fiação;
  - bonde 12 montado com peças simples: inteiro, arco, em chamas e queimado;
  - grade da Estação Aurora;
  - grupo com o modelo do operador;
  - a outra Hellem com o modelo dela.
- **Na fase de arte:** um bonde e a entrada do metrô pelo Meshy (~70 créditos), se o greybox não segurar de perto.

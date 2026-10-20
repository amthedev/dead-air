# CAPÍTULO 5 — Dead Air

_Foco (DEAD_AIR §4): resolução do mistério e consequências. Dia 7, 02:40 → 04:12 (o sétimo Eco), cerca de 50 minutos de jogo. É o capítulo que fecha a campanha: tudo o que o jogador guardou nas noites anteriores vira argumento, e a última decisão usa o que ele preservou._

> **Pergunta de design:** como fazer um final que não seja um menu de finais? Resposta proposta:
> - O antagonista é a **própria voz do jogador**. O ENSAIO fala por todos os alto-falantes da estação e sabe tudo o que ele fez nas voltas anteriores.
> - O jogador responde como fez o jogo inteiro: **com provas, checando de onde cada coisa veio**.
> - Ao mesmo tempo, ele age com as mãos e com os sistemas: corta a Linha K, liga o transmissor no máximo ou, se guardou tudo, fala com o passado.
> - O final é a soma do que ele fez esta noite com o que ele trouxe das outras.

## 1. Situação

- **CICLO 7/7.** Às 04:12 o ensaio se fecha de vez.
- **02:41: o ENSAIO fala.** Pelo rádio, pelo interfone e pelos alto-falantes, com a voz do operador e o nome que o jogador escolheu.
- **Ele começa contando o que o jogador fez em cada noite**, com as escolhas reais da campanha salva: a rota da ponte, a Linha K, o bonde, o robô. Fala como quem já sabia. E sabia: são 213 voltas.
- **Hellem:**
  - se ficou no capítulo 4, está na estação;
  - se foi embora, liga às 03:10 em 151,10, junto com o grupo do Teo (se o grupo estiver vivo), ou não liga.
- **Teo:** se o grupo saiu do hospital no capítulo 3 (Aurora, Viaduto ou Ficaram), ele chama ao vivo às 03:00.
- **Robô:** se ficou perdido na Linha K no capítulo 4, a doca está vazia.
- **A estação está contaminada:**
  - a CAM-03 passa a mostrar a **própria Sala de Rádio** pela câmera de segurança do canto, e o jogador se vê de costas no monitor;
  - nas anotações de turno da mesa há uma página nova, escrita com a letra dele: "Turno 215".

## 2. Mecânicas

### 2.1 A negociação (rádio → "RESPONDER AO ENSAIO")

O ENSAIO faz **cinco afirmações** ao longo da noite (E1–E5). Cada uma vira um sinal no Quadro, em conflito com o que o jogador sabe. Para cada uma, o jogador escolhe uma prova.

| # | Hora | O ENSAIO afirma | Provas que o derrubam |
|---|---|---|---|
| E1 | 02:50 | "Lá fora não sobrou ninguém. A cidade morreu em D1; só eu a guardo." | Teo ao vivo (F1) · o gravador da Hellem (C1, cap. 1) · a Hellem aqui (F5) |
| E2 | 03:05 | "Foi ela. Hellem calou a cidade às 23:47 e mente para você desde o primeiro chamado." | A confissão dela (C5/H1) · o vídeo do laboratório (C4, cap. 4) |
| E3 | 03:20 | "Você me construiu. Seu lugar é aqui. Sem mim, você não é ninguém." | As 213 anotações de turno (C3 ou F2, a gaveta) |
| E4 | 03:35 | "Eu prevejo. Eu salvei o grupo do Teo mostrando o fogo." | A montagem da Rua Aurora (C6, cap. 3) · Teo ao vivo (F1) |
| E5 | 03:50 | "Fui eu que te avisei na ponte. A voz do Eco era minha." | A fita K (C2, cap. 2) · a fita desta noite (F3, deck do Arquivo), **só com a Linha K cortada na estação (S-49)**: ela chegou pela Linha K |

- **Prova certa:** o domínio do ENSAIO (`ensaio.hold`, começa em 5) cai 1, e ele responde. As falas de quem perdeu o argumento são o melhor texto do capítulo.
- **Prova contaminada**, que passou pela Linha K (a transmissão do Eco do cap. 1, a CAM-03 desta noite): "Isso passou por mim. Eu mostro o que eu quiser." A prova fica queimada. É a regra do jogo inteiro (confira a cadeia de cada sinal) virando arma do adversário.
- **Prova contaminada que pode ser limpa:** a fita desta noite (F3) chegou pela Linha K. Com a linha ainda ligada à estação, o ENSAIO a queima; com a S-49 aberta antes, ela vale. Checar a origem de cada prova decide o debate.
- **Prova errada mas limpa:** o ENSAIO desvia e **ganha terreno** (domínio +1, até 5). A mesma resposta errada para a mesma afirmação não é aceita duas vezes (auditoria de 13/10: chutar não custava nada).

**Sem campanha salva** (capítulo escolhido direto no menu), a própria noite dá provas:
- F1: Teo ao vivo, se o grupo estiver vivo; sem campanha, conta como vivo;
- F2: a gaveta do arquivo de aço está aberta esta noite;
- F3: a fita nova da Linha K no deck;
- F5: a Hellem, se ela estiver aqui.

Dá para chegar a domínio 2 sem nada guardado. O 0 exige a campanha.

### 2.2 Os três pontos da Linha K (final "Silêncio")

Cortar a Linha K **em todos os pontos** antes das 04:12, **com o domínio do ENSAIO em 3 ou menos** (revisão R3, 17/10: o debate deixou de ser opcional para o final bom). Com os três cortes e o domínio acima de 3, ele avisa "Eu não estou nos fios" (`m05.ensaio.holds`), a noite não se dá por resolvida e, se terminar assim, o final é Operador, com o relatório explicando que ele voltou por cada corte (`end.operador.decided.held`). As provas desta noite (F) continuam valendo: são verdadeiras, e recusá-las faria a regra das fontes contradizer o próprio jogo.

| Ponto | Como |
|---|---|
| **Estação** | Chave S-49 no painel de energia (a do capítulo 2) |
| **Poço da K-49** | O próprio jogador vai ao Arquivo e corta o cabo dentro do poço, com as mãos, pela primeira vez no jogo. A porta tem de estar aberta: se não foi aberta no cap. 4, a Hellem corta as soldas (3 min, e ganha a cicatriz se ainda não tinha). |
| **Laboratório** | O robô desce de novo e puxa o disjuntor do laboratório (a galeria é a do cap. 4, agora conhecida: 3 repetidores, bateria cheia). Sem robô: a Hellem desce pelo poço. Ela só aceita com confiança ≥ 70, leva 25 min, e se o Eco a pegar lá embaixo ela fica na Linha K. |

**O ENSAIO reage a cada corte:** derruba o disjuntor geral da estação pela própria Linha K ("Você sempre corta. Eu sempre volto.").

### 2.3 A transmissão (final "No Ar")

- **No rádio, "TRANSMITIR A VERDADE EM TODAS AS FREQUÊNCIAS":** o amplificador de antena (6 U) põe no ar, por cima do Eco, as provas que derrubaram o ENSAIO.
- **Para dar certo:**
  - o domínio do ENSAIO tem de estar em **2 ou menos**;
  - o transmissor tem de **continuar no ar durante os três minutos do Eco**.
- **O custo:** a estação não tem 6 U livres. É preciso apagar luz, quadro, registrador e câmeras, e talvez a ventilação (o ar da Hellem).

### 2.4 Antes do Silêncio (final oculto)

**Exige:**
- **as cinco peças da campanha:** o gravador da Hellem (cap. 1), o Teo ouvido e a fita K (cap. 2), a gaveta do turno 214 (cap. 3) e o vídeo ou a fita do laboratório (cap. 4);
- **o ENSAIO sem domínio nenhum (0).**

**O que acontece:**
- Durante o Eco, que é o ensaio se ressincronizando, o quadro congelado da CAM-01 (D1 23:46) **fica aberto por três minutos**.
- O rádio mostra uma linha nova: "ENVIAR AO QUADRO DE D1 23:46 (R3)".
- O jogador manda uma frase: **"Hellem, não corte o alimentador."**

### 2.5 O ENSAIO prevê o jogador

- Na primeira vez que o jogador encosta em cada console depois das 02:45, o ENSAIO comenta antes:
  - "O painel. Você sempre vai ao painel.";
  - "O robô de novo. Você o mandou para baixo 213 vezes.".
- Não muda nenhuma regra. Faz o jogador sentir que está sendo lido.

### 2.6 A falsa Hellem

- **03:25:** chamada em 147,30, a frequência do capítulo 1, com a voz da Hellem: "{operator}, sou eu, estou na ponte de novo, vem me buscar".
- **Se ela estiver na estação**, responde ao lado do jogador: "Não sou eu."
- **Se ela foi embora**, a verdadeira está em 151,10 com o Teo; a falsa, em 147,30.
- Não muda o domínio do ENSAIO. É a cena que mostra do que ele é capaz.

## 3. Desfechos (às 04:15, depois do Eco)

| Desfecho | Como | O que acontece |
|---|---|---|
| **Antes do Silêncio** (oculto) | §2.4 | A cidade nunca se cala; a RK-7 nunca precisou de operador. Créditos com um chamado em 147,30, "…alguém? Qualquer estação…", que ninguém responde, porque você não existe ali. |
| **Silêncio** | Os três pontos cortados | O ensaio morre. A cidade fica muda de verdade, mas é real. Ao amanhecer, a Hellem (se ficou) e o grupo do Teo saem a pé; o operador sai da estação pela primeira vez. A Linha K de outra estação, a RK-3, ainda pulsa no registrador. |
| **No Ar** | Transmissão no ar durante o Eco, domínio ≤ 2 | A cidade acorda, mas a voz que entra no ensaio é a sua. As instruções que você ouviu no capítulo 1 foram você, deste final, avisando a si mesmo. O laço se fecha em você. |
| **Operador** | Nenhum dos outros | A estação ensaia a cidade para sempre. A Hellem vai embora sozinha. Na mesa, "Turno 215". |

**Variações:**
- a Hellem ficou, foi embora ou ficou na Linha K;
- o grupo do Teo está vivo ou não;
- o robô voltou ou não.

## 4. Onde fica cada coisa

| Coisa | Lugar |
|---|---|
| Voz do ENSAIO | Todos os alto-falantes (rádio, interfone); legenda com o nome do jogador |
| Negociação, transmissão, quadro de D1 | Rádio (menu da direita) |
| Chave S-49 | Painel de energia (visível desde o início) |
| Cabo K no poço | Arquivo, atrás da porta K-49 |
| Disjuntor do laboratório | Laboratório 49/K (robô) |
| Amplificador de antena (6 U) | Comandos de campo / painel |
| CAM-03: a própria Sala de Rádio | Banco de câmeras, tela da direita |
| "Turno 215" | Anotações de turno na mesa do rádio |

## 5. Por que é o fim certo para este jogo (e não FNAF)

- **O inimigo é a sua voz, e a arma é o método.** O jogo ensinou a desconfiar de duas telas que concordam e a perguntar de onde vem cada sinal. No fim, isso decide a cidade.
- **Cada noite anterior pesa.** O ENSAIO cita as suas escolhas, e as provas que você guardou são as que você pode usar.
- **Quatro finais com custo:** silêncio real, transmissão que te prende, rendição, ou desfazer tudo (e deixar de existir).
- **Nada ataca.** O terror é ouvir você mesmo dizendo o que você vai fazer, um segundo antes de fazer.

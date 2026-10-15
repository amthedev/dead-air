# DIVERSÃO — o que os livros e os jogos parecidos ensinam, e o que muda no DEAD AIR

_15/10/2026. Base: os livros clássicos de game design, os jogos com a mesma proposta do nosso e o que os playtests mostraram (`PLAYTEST_02.md`, `PLAYTEST_03.md`). Cada ideia termina numa ação concreta no jogo._

## 1. O que os livros dizem

| Livro | A ideia central | O que isso diz sobre o DEAD AIR |
|---|---|---|
| **Raph Koster — _A Theory of Fun for Game Design_** | Diversão é aprender um padrão novo. Fica chato quando o padrão já foi dominado (repetição) ou quando não dá para enxergar padrão nenhum (ruído). | Cada noite precisa trazer um padrão novo; ela traz (quadro → energia → linha do tempo → robô → debate). O risco está no **ruído**: "(independente 1)" sem explicação, túnel escuro sem pista, letra de 9 px. E na **repetição**: andar de um console a outro várias vezes. |
| **Jesse Schell — _The Art of Game Design: A Book of Lenses_** | Usar "lentes": curiosidade, surpresa, feedback, **curva de interesse** (gancho, subidas, picos, clímax) e as regras de um bom enigma (objetivo claro, começo fácil, sensação de progresso, sensação de que tem solução, dicas, e no fim a resposta). | Espera morta quebra a curva de interesse. Clicar sem resposta quebra o feedback. Achar o duto sem pista quebra a "sensação de que tem solução". |
| **Mihaly Csikszentmihalyi — _Flow_** | O estado de "fluxo" pede três coisas: objetivo claro, feedback imediato e desafio do tamanho da habilidade. | O registrador da noite 2 (esperar 30 s sem saber) e o disjuntor bloqueado sem aviso tiravam o feedback; foi onde o Allan travou. |
| **Scott Rogers — _Level Up!_** | Nunca faça o jogador esperar sem motivo. Ele precisa sempre saber o que fazer a seguir. Ensine fazendo, não com texto. | Segurar [T] por minutos é espera sem motivo. O objetivo que continuava "decida" depois da decisão quebrava o "o que fazer a seguir". |
| **Jesper Juul — _The Art of Failure_** | Perder é aceitável, e até bom, quando parece justo: o jogador entende por que perdeu e o que faria diferente. | Perder por 15 s na SE-07 sem explicação é o contrário disso. O relatório do fim tem de dizer **o que aconteceu, quando e por quê**. |
| **Celia Hodent — _The Gamer's Brain_** | Percepção, atenção e memória são limitadas: o jogo precisa de sinais claros, texto legível, pouca carga para lembrar e o que importa destacado. | O quadro de sinais é uma "memória externa" (ótimo). Texto pequeno em 1080p, avisos cobrindo o conteúdo e números sem rótulo ("12 m" de quê?) pesam na cabeça. |
| **Steve Swink — _Game Feel_** | Controlar algo em tempo real só é gostoso com resposta rápida, espaço legível e acabamento (som e efeito na hora certa). | Dirigir o robô (inércia, escuro) e o "contato real" do `ACABAMENTO.md` são exatamente isso. |
| **Tynan Sylvester — _Designing Games_** | A emoção vem de decisões que importam e cujas consequências o jogador entende. | A causalidade de sinal é o ponto forte. A consequência precisa aparecer e ser explicada (relatório, falas). |

## 2. Os jogos com a mesma proposta

| Jogo | O que ele faz bem | O que pegamos dele |
|---|---|---|
| **Return of the Obra Dinn** (Lucas Pope) | Dedução pura, com um caderno que guarda tudo. A conferência é em lote: três respostas certas de uma vez, para ninguém acertar no chute. Sem relógio na dedução. | O nosso CONFERIR da linha do tempo ("fecha / N fora do lugar") segue a mesma ideia. Falta não punir o raciocínio com o relógio (a conferência de 2 min engolia a chamada do Teo). |
| **Papers, Please** (Lucas Pope) | Cada dia traz **uma regra nova**. Os dias são curtos e a consequência aparece no dia seguinte. | Já é a nossa estrutura de noites. O que falta: noites sem "meia hora vazia" no fim. |
| **Her Story** / **Telling Lies** (Sam Barlow) | A curiosidade do jogador dirige tudo; nada é trancado por tempo. | Prova nova = pergunta nova. Os cartões do quadro fazem isso; manter cada cartão gerando uma pergunta. |
| **Outer Wilds** (Mobius) | O progresso é **conhecimento**, não item. O diário de bordo lembra pelo jogador. O loop de tempo é o próprio mistério. | O ENSAIO e as voltas são o nosso loop. Lembrar sempre o que o jogador já sabe (quadro, objetivo opcional) e dar a cada volta algo novo para entender. |
| **Firewatch** (Campo Santo) | A relação com a Delilah, só por rádio, é o jogo. Conversas curtas e frequentes enchem os momentos calmos de personagem. | É a Hellem. Os silêncios longos podem virar conversa: comentários dela sobre o que o jogador está fazendo, escolhas rápidas de resposta. |
| **Duskers** (Misfits Attic) | Drones em naves escuras, guiados por uma **planta esquemática** que vai sendo revelada. O medo vem de não ver. | O robô. O jogador precisa de um mapa que se desenha conforme ele anda, com "você está aqui" e o que já descobriu (o duto, o cabo K). |
| **Iron Lung** (David Szymanski) | Medo com um instrumento só e informação limitada. Curto e sem tempo morto. | Limitar a informação dá medo, mas cada minuto precisa ter tensão. |
| **Observation** (No Code) | Você é o sistema da estação: câmeras, portas, dados. A história vem de operar sistemas. | É a nossa base. Cada ação de sistema responde na hora, com som e luz no lugar certo. |

## 3. O DEAD AIR comparado

**O que já está no nível desses jogos**
- O **quadro de sinais** com origem, dependência e conflito (igual ao caderno do Obra Dinn e ao diário do Outer Wilds). Os playtests apontam que é o coração do jogo e que funciona.
- **Uma regra nova por noite**, como em Papers, Please.
- **Momentos fortes:** a CAM-04 com o bonde que queima e "desqueima", a gaveta dos 213 turnos, o "Eu não tenho cicatriz".
- **Nada ataca o jogador:** o medo vem da investigação (identidade "não FNAF").

**Onde ficava chato, e o que já foi feito**

| Problema | Princípio quebrado | Estado |
|---|---|---|
| Esperar sem nada a fazer (fim das noites) | Rogers, Schell (curva) | Agente fazendo o relógio acelerar sozinho quando não há nada a decidir |
| Clicar e nada acontecer | Flow (feedback) | Corrigido (ANALISAR, disjuntor, registrador) |
| Achar o duto no escuro | Schell (sensação de solução), Duskers | Placa "BASE 12 m", fala da Hellem, cabo K na parede até o duto e planta do túnel que se desenha: feitos |
| Perder por 15 s sem entender | Juul | Arco mais tarde e relatório dizendo a hora (agente fazendo) |
| Texto pequeno, aviso por cima | Hodent | Avisos corrigidos; escala do HUD em 1080p com um agente |
| "Confie em mim" sempre funcionava | Koster (sem padrão para aprender) | Corrigido (pede confiança) |
| Jargão sem explicação | Koster (ruído) | Corrigido ("1 fonte independente") |

## 4. O que ainda falta: melhorias novas, em ordem

1. **Dica no tempo certo, na voz da Hellem** (Schell: "dê dicas"; Rogers). Se o jogador fica vários minutos sem progredir no mesmo passo, a Hellem comenta algo que aponta a direção sem dar a resposta, e uma segunda vez fica mais clara. É diegética, só acontece para quem travou e não aparece na tela como instrução. _Feito sem decisão nova: é o que o Allan pediu ("não ficar chato")._ **Feito em 15/10:** `data/nudges/m01.json` … `m05.json` dizem, por passo do objetivo (as mesmas chaves de `data/hints/`), depois de quantos minutos reais sem progresso vem cada fala; o `Nudges` (`scripts/sim/nudges.gd`) conta só com a noite rodando e o rádio/interfone em silêncio, nunca com chamado pendente, nunca duas vezes (fica no save). 57 falas novas da Hellem (5, 20, 10, 10 e 12 por noite), no roteiro de dublagem. Na noite 5, se ela foi embora, ninguém dá a dica.
2. **Todo final explica a causa** (Juul). Hoje só a SE-07 vai dizer a hora do erro. O relatório de cada noite deve dizer o que aconteceu, quando e por quê, em linguagem da história. _Feito sem decisão nova._
3. **Planta do túnel que se desenha** (Duskers), no console do robô: trechos já percorridos, "você está aqui", o duto e o cabo K quando descobertos. _Feito em 15/10 (`TunnelPlan`, console do robô; veja PLAYTEST_03, problema 1)._
4. **Conversa nos momentos calmos** (Firewatch): a Hellem comentando o que o jogador faz, com escolhas rápidas de resposta. Enche o silêncio de personagem, mas **acrescenta falas à dublagem**. _Precisa da decisão do Allan._
5. **Curva de interesse medida** (Schell): para cada noite, o tempo real entre acontecimentos que importam (o agente do tempo morto mede). Meta: nada passar de ~2 min reais sem algo novo para ver, decidir ou ouvir.

## 5. Regras para conferir cada mudança futura

- Toda ação tem resposta visível em menos de 1 s (Flow).
- O jogador sempre sabe o próximo passo, se quiser saber (objetivo opcional, dica da Hellem).
- Nenhuma derrota sem explicação de causa e hora (Juul).
- Nenhuma espera longa sem nada a fazer (Rogers).
- Texto legível a 1280×720, e nada cobrindo o conteúdo do console (Hodent).
- Cada noite traz uma regra nova e não repete a anterior (Koster, Papers, Please).

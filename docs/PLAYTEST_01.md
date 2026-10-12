# PLAYTEST 01 — Autoteste do Portão B

_12/10/2026. O Allan delegou o Portão B ao Claude: jogar, responder às perguntas e melhorar. A medição usou `dev/playtest_timeline.gd`, uma partida roteirizada de um "jogador curioso de primeira viagem". Ela cobra tempo real de caminhada (2,1 m/s), leitura e manuseio, e registra o relógio da missão a cada passo. Também foram usadas capturas da estação._

> **Limite honesto:** dá para medir confusão, espera e furos de design. "Divertido" é um julgamento humano. Antes de gastar créditos com arte final, alguém deve jogar pelo menos 10 minutos.

## Antes das mudanças

| Momento | Tempo real | Relógio |
|---|---|---|
| Primeiro contato com Mara | 1,6 min | 03:02 |
| Decisão tomada (passarela, com o livro de obras) | 3,6 min | 03:05 |
| Esperando Mara andar (sem segurar T) | **+7,3 min** | 03:06 → 03:21 |
| Elevador | +1,5 min | 03:24 |
| **Total até o fim das decisões** | **12,9 min, ~65% de espera** | |

## As cinco perguntas

**1. Diverte?**
- **Em parte.** A atmosfera e a ideia de fontes que se contradizem funcionam.
- O conflito no Quadro ("intacta × comprometida") e a CAM-03 com carimbo do futuro são os pontos altos.
- **Mas a missão era resolvida sem deduzir nada:** bastava achar um documento que dissesse "passarela liberada".
- As pistas mais legais (a câmera congelada, a fita do colapso) eram **opcionais**: o jogador nunca precisava entender a Causalidade de Sinal.

**2. O que confundiu?**
- Não havia aviso quando um sinal era registrado. O jogador não sabia que olhar a câmera "contava".
- Um console sem energia mostrava só uma tela preta, sem explicação (o deck de fita precisa de energia ligada em outra sala).
- No menu de argumentos, as evidências apareciam só como códigos (S11), sem contexto claro de quando cada uma serve.

**3. O que ficou chato?**
- **A espera.** Depois de decidir, eram 7 a 9 minutos reais olhando para Mara andar sem nada acontecer.
- **Três viagens até a sala de Energia** só para apertar o portão e o elevador.

**4. Momento mais forte e mais fraco**
- **Mais forte:** a CAM-03 mostrando Mara no elevador às 03:24, com carimbo 03:58. E o desabamento, com 40 s de silêncio no rádio.
- **Mais fraco:** a espera no fim, e a sensação de "vasculhar até achar o papel certo".
- **Visual** (o Allan também apontou): paredes, luz e sombras genéricas.

**5. Final obtido:** Travessia pela passarela, confiança 65. Decidido em 3,6 minutos porque o livro de obras resolvia tudo.

## O que mudou

| Problema | Mudança |
|---|---|
| Dava para resolver sem deduzir | **Mara só larga a pista se for convencida de que ela é insegura** (opção "A PISTA NÃO É SEGURA" no rádio). Antes disso, recusa qualquer outra rota: "Primeiro me dá um motivo". |
| A Causalidade de Sinal era decorativa | Um sensor sozinho perde: "dois contra um" (câmera + boletim). Ele vence quando o jogador mostra que **o boletim só repete a câmera** (abrir os metadados do S01) ou que **a câmera está congelada**. |
| As pistas da câmera congelada eram opcionais | O Quadro ganhou **ANALISAR** nos conflitos. **I1**: postes acesos (CAM-01) × setor N2 sem energia (novo sinal S14, quadro da rede). **I2**: asfalto seco (CAM-01) × chuva (Mara, CAM-02). Ambos concluem que a CAM-01 é um quadro congelado. |
| A armadilha pegava quem já tinha deduzido | Depois que Mara duvida da pista, abrir o portão da pista não a faz atravessar. |
| Espera morta | **Enquanto Mara caminha, o tempo corre 4×** (com aviso na tela). Ela **fala durante o trajeto** (6 falas novas), avisa quando está parada num portão trancado ou no elevador sem energia, e o tempo acelera até o Eco depois que ela chega. |
| Viagens até a Energia | **Comandos de campo** na Sala de Rádio (portões, elevador, bomba, SG-N2), usando o mesmo orçamento de 12 U. Cortar outras cargas e rearmar o disjuntor continuam na sala de Energia. |
| Falta de aviso | Avisos na tela de **novo sinal**, **conflito** e **falta de energia**, com o nome da carga e a sala onde ligar. |
| Paciência que nunca apertava | Mara reclama às 03:25, decide às 03:35 e sai sozinha às 03:45 (antes: 03:35/03:40/03:50). |
| Visual genérico | Texturas PBR reais (CC0, ambientCG): concreto com marcas de fôrma, piso gasto, reboco pintado, aço, chapa xadrez. Também entraram colunas, vigas, molduras de porta com faixa de perigo, tubulação, cabos, manchas de umidade, poças, arandelas no corredor e luz fluorescente fria na oficina. Ainda: sombras suaves (PCSS), presets de qualidade e iluminação global em tempo real (SDFGI) no preset alto. |

## Depois das mudanças (mesmo jogador)

| Momento | Tempo real |
|---|---|
| Primeiro contato | 1,6 min |
| Investigação: câmeras, sensor, boletim, metadados, mapa | até 3,1 min |
| Convencer Mara: um sensor sozinho perde, sensor + dependência ganha | 3,4 min |
| Rota proposta e portão aberto pelos comandos de campo | 4,1 min |
| Mara caminhando, falando no caminho, com o tempo a 4× | **+1,9 min** (antes 7,3) |
| Elevador | +0,4 min |
| **Total** | **6,6 min, ~35% de espera** |

Um jogador que não sabe a resposta leva mais tempo. Ele precisa descobrir por que "dois contra um" vale e encontrar o quadro da rede ou os metadados. Os 6,6 minutos são o caminho mais curto possível.

## Ainda em aberto

- **A missão é curta para a meta de 25–40 min.** Para aprofundar:
  - o arquivo da CAM-02;
  - mais um conflito que exija o robô;
  - consequências de energia mais apertadas.
- **Desempenho da passada visual:** em medição. O jogo do Allan estava aberto ao mesmo tempo e distorceu os números. Os presets de qualidade (alto, médio, baixo) existem, com o médio como padrão.
- Os sets da cidade e a Mara continuam em greybox.

## Iteração 3 (mesmo dia): luminárias, recortes e aprofundamento

**Retorno do Allan:** numa captura, uma lâmpada atravessava uma viga do teto, e as luminárias pareciam genéricas.

- **Revisão automática de peças se atravessando** (`Station.qa_overlaps()` e o teste `test_station_qa.gd`). Ela achou 24 casos: lâmpadas em vigas e colunas, canos e cabos atravessando vigas e colunas, a caixa de emergência na moldura da porta. **Todos corrigidos.** O teste falha se algum voltar.
- **Luminárias reais do Meshy** (`meshy-t2`, 72 créditos): pendente esmaltado, arandela de bunker em ferro fundido, caixa de emergência e fluorescente em calha.
  - O pendente joga um cone de luz para baixo, com sombra, mais um preenchimento fraco. Assim a gaiola não projeta sombras gigantes.
  - A fluorescente fica pendurada por hastes, abaixo da viga.
- **Desempenho:** o SSAO e a neblina eram os custos maiores; os presets médio e baixo usam versões mais baratas. Números no `STATUS.md`.
- **Passarela:** o livro de obras deixou de ser a resposta. É preciso provar que a passarela aguenta hoje (extensômetro, robô ou fita TX).
- **Fita da CAM-02** no Arquivo: Mara no pátio às 02:10 e uma segunda figura com o mesmo andar.
- **Ritmo, para quem já sabe a resposta:** 9,0 min (antes, 6,6). O aquecimento do extensômetro dá uma janela natural para investigar outra coisa.

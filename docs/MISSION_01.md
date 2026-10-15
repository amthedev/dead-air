# MISSÃO 1 — A Ponte Norte

_Capítulo 1, "Primeiro Contato". Esta é a missão do protótipo (Fase 1) e depois do vertical slice (Fase 3). Duração alvo: 25 a 40 minutos._

> **Pergunta que a missão responde:** investigar sinais, cruzar evidências e decidir é divertido por si só?

## 1. Resumo

É a madrugada do **Dia 3** do Silêncio, na cidade de **Karst**. Às 03:00, **Hellem** entra em contato pela primeira vez. Ela está abrigada na cabine de pedágio da **cabeceira leste da Ponte Norte** e precisa chegar ao lado oeste, onde fica o acesso à **Linha Norte** do metrô e, embaixo dele, a estação **RK-7**.

O boletim oficial e a câmera da ponte dizem que a ponte está intacta, mas o sensor de vibração diz que ela está comprometida. Hellem pede que o jogador abra o portão da pista.

**Prazo:** às **04:12** acontece o **Eco**, uma queda total de sinal que se repete toda madrugada desde o Silêncio. Se Hellem estiver ao ar livre nessa hora, o contato se perde.

O jogador tem cerca de 70 minutos de jogo, energia limitada e cinco fontes de informação que não concordam entre si.

## 2. A verdade (estado real do mundo)

O jogador não vê esta tabela; os sinais derivam dela.

| Fato | Valor real | Desde |
|---|---|---|
| `ponte.pista` | **Comprometida.** O pilar P2 trincou e o vão P1–P2 desaba com qualquer peso de pessoa. | D1 23:47 |
| `ponte.passarela` | **Íntegra.** A passarela de pedestres tem pilares próprios (W1, W2). | — |
| `ponte.portao_pista` | Fechado, com trava da Defesa Civil. Só a estação abre (pulso de 1 U). | D2 |
| `ponte.portao_passarela` | Fechado, com fechadura eletromagnética. Só a estação abre (pulso de 1 U). | — |
| `cam01.feed` | **Congelado.** O relé R3 travou e reenvia o último quadro bom (D1 23:46) com o carimbo de hora do próprio relé. | D1 23:47 |
| `setor_n2.energia` | Desligado. Os postes da ponte estão apagados. | D1 23:48 |
| `tunel.servico` | Alagado no trecho central. Drena com a válvula V-3 aberta **e** a bomba ligada por 12 min. | D1 |
| `patio.portao_oeste` | Acorrentado. O caminho é pelo viaduto do pátio. | D2 |
| `patio.vagao` | Tombado sobre a via principal do pátio. | D1 |
| `linha_norte.elevador` | Sem energia. A estação pode alimentar (3 U por 3 min). | D1 |
| `clima` | Chuva forte. | D3 02:30 |
| `eco` | 04:12 todo dia, 3 minutos sem sinal nenhum. | D2 |

## 3. Mapa da área

```
          OESTE                          CANAL RIBEIRA                 LESTE
  N
  ↑   ┌──────────────────────┐        ║         ║        ┌──────────────────────────┐
      │ Linha férrea         │════════╬═════════╬════════│ PÁTIO FERROVIÁRIO  [CAM-02]│
      │                      │  ponte ferroviária        │ vagão tombado na via       │
      │                      │        ║         ║        │ portão oeste (acorrentado) │
      │                      │        ║         ║        │ viaduto do pátio (livre)   │
      │ ACESSO LINHA NORTE   │        ║         ║        └────────────┬─────────────┘
      │ [CAM-03] elevador    │        ║         ║                     │ rua do pátio (12 min)
      │                      │  passarela  W1  W2  (íntegra)          │
      │       cabeceira oeste│────────╫─────────╫────────┌────────────┴─────────────┐
      │                      │════════╬═══P1════P2═══════│ CABECEIRA LESTE  [CAM-01]  │
      │                      │  pista (P2 trincado)      │ cabine de pedágio — HELLEM   │
      └──────────┬───────────┘        ║         ║        │ sensor VS-N1 no pilar P2   │
                 │ elevador (−40 m)    ║         ║        └────────────┬─────────────┘
      ┌──────────┴───────────┐        ║         ║                     │ escada de serviço
      │ RK-7 (subterrânea)   │        ║         ║                     │
      │ oficina do robô ═════╪════ túnel de serviço ═══ [V-3] ════════╧══ saída leste
      └──────────────────────┘    (alagado no meio; junção do VS-N1; janela de inspeção P2)
```

## 4. As 3 câmeras

Cada câmera tem **feed ao vivo** e **arquivo** (gravações com carimbo de hora, reproduzidas no deck do Arquivo).

| Câmera | Ao vivo | No arquivo | Papel na missão |
|---|---|---|---|
| **CAM-01 · Ponte Norte, cabeceira leste** | Pista intacta, postes **acesos**, asfalto **seco** e um saco plástico parado no ar. O carimbo parece atual (vem do relé R3). | Fita de **D1 23:46–23:49**, danificada. Recuperá-la no deck (1 U, 6 min de jogo, ajuste de *tracking*) mostra o quadro idêntico ao "ao vivo", depois um clarão às 23:47, o pilar P2 trincando, a pista cedendo e os postes apagando às 23:48. | **A câmera mente sem ninguém mentir.** O jogador pode descobrir que o feed está congelado de quatro jeitos (seção 5.1). |
| **CAM-02 · Pátio ferroviário** | Confiável, com baixa taxa de quadros. Mostra o vagão tombado bloqueando a via principal e o portão oeste com **corrente**. Chuva visível. | **D3 02:10:** Hellem atravessa o pátio, olhando para trás duas vezes. | Confirma o relato de Hellem (**confiança**) e contradiz o mapa oficial, que diz "portão aberto". Necessária para guiar a rota longa. |
| **CAM-03 · Acesso Linha Norte** | Entrada do metrô escura, porta do elevador e a lâmpada indicadora **apagada** (sem energia). | Vazio desde D2. | Mostra que o elevador precisa de energia. Às 03:24 de jogo, por 20 s, o feed mostra **Hellem chegando ao elevador com o carimbo D3 03:58:14**, enquanto ela ainda está na ponte falando com o jogador. É uma semente do mistério; não é necessária para resolver a missão. |

## 5. Sinais e contradições

Cada informação é um **sinal**: uma afirmação sobre um fato do mundo, com fonte, horário, cadeia de transmissão, dependências e confiabilidade (oculta, deduzida pelo jogador). Os sinais descobertos vão para o **Quadro de Sinais** (terminal da Sala de Rádio), que mostra os conflitos automaticamente. O quadro **nunca diz qual lado é verdade**.

| ID | Fonte | Horário | Afirma | Depende de | Verdade | Como se obtém |
|---|---|---|---|---|---|---|
| `S01` boletim DC | Gerador automático de boletins da Defesa Civil (152,4 MHz, a cada 30 min) | D3 03:00 | pista **intacta**; rota ferroviária **livre** | **CAM-01** (classificador automático) e **mapa oficial** | falso / falso | Sintonizar o rádio. A dependência aparece ao abrir os metadados no Quadro. |
| `S02` CAM-01 ao vivo | Câmera da ponte via relé R3 | "D3 03:0x" (carimbo do relé) | pista **intacta** | — | falso (congelado) | Banco de câmeras |
| `S03` VS-N1 | Sensor de vibração no pilar P2 | contínuo | pista **comprometida** (4,1 mm/s; limite 2,5) | — | verdade | Painel de sensores. **Com a bomba ligada, a leitura vira ruído** (nota técnica no próprio painel). |
| `S04` SG-N2 | Extensômetro da passarela | contínuo, depois de ligado | passarela **íntegra** (12% do limite) | — | verdade | Ligar (2 U + 4 min de aquecimento) |
| `S05` mapa oficial | Base cartográfica da estação, revisão ago/2048 | 2048 | passarela **interditada**; portão do pátio **aberto**; túnel **seco** | — | obsoleto (3 falsos) | Mesa de mapa |
| `S06` relatos de Hellem | Hellem, pelo rádio | ao vivo | "a ponte parece inteira daqui"; "tem um vagão tombado no pátio"; "o túnel está cheio d'água, olhei pela grade" | visão dela, de noite e na chuva | parcial / verdade / verdade | Conversa |
| `S07` CAM-02 ao vivo | Câmera do pátio | ao vivo | portão oeste **fechado**; via principal **bloqueada** | — | verdade | Banco de câmeras |
| `S08` fita CAM-01 D1 | Arquivo, fita danificada | D1 23:46–23:49 | pista **comprometida**; feed da CAM-01 **congelado** | — | verdade | Deck do Arquivo (1 U, 6 min) |
| `S09` registro local VS-N1 | Caixa de junção no túnel | D1 → agora | pista comprometida desde D1 23:47 | — | verdade | Robô conecta na junção |
| `S10` inspeção do robô | Câmera do robô na janela de inspeção | ao vivo | pista **comprometida** (trinca no P2); passarela **íntegra** (W1/W2) | — | verdade | Robô |
| `S11` livro de obras | Documento em papel, no Arquivo | 14/09/2048 | passarela **liberada** ("atualizar mapa: pendente") | — | verdade | Ler no Arquivo (grátis, custa caminhada) |
| `S12` fita TX "RK-7 / D4" | Rolo de transmissão no Arquivo | gravado **D4 03:40**, recebido **D2 04:12** (durante o Eco) | "Hellem… não pela pista… a passarela [ruído]… o túnel [ruído]…" (voz: **OPERADOR RK-7, 97%**) | desconhecida | verdade (nesta missão) | Deck do Arquivo (1 U, 4 min) |
| `S13` CAM-03 anomalia | CAM-03 via relé R5 | carimbo da fonte **03:58:14**, recebido 03:24 | Hellem no elevador | desconhecida | — (mistério) | Estar olhando a CAM-03 por volta das 03:24, ou rever o registro de sinais |

### 5.1 Como o jogador pode descobrir que a CAM-01 está congelada

1. **Energia.** O mapa de setores da Sala de Energia mostra "N2: SEM ENERGIA desde D1 23:48", mas os postes no feed estão acesos.
2. **Clima.** Hellem diz que está chovendo forte, mas o asfalto do feed está seco e a CAM-02, a 400 m, mostra chuva.
3. **Imobilidade.** O saco plástico nunca se move e o contador de quadros nos metadados não avança.
4. **Arquivo.** A fita de D1 23:46 é idêntica, quadro a quadro, ao "ao vivo".

**A lição do sistema:** S01 e S02 concordam, mas S01 **depende** de S02. Duas fontes que concordam não são duas confirmações se uma copia a outra. O Quadro mostra a dependência quando o jogador abre os metadados do boletim.

## 6. O dilema e as soluções

Às 03:06, Hellem pede: _"Abre o portão da pista. O boletim diz que está livre."_

| Rota | O que exige | Tempo de Hellem | Energia | Resultado se feito certo |
|---|---|---|---|---|
| **A. Passarela** | Convencer Hellem (o mapa diz "interditada"). Abrir o portão da passarela. | 8 min de travessia + 6 até a Linha Norte + elevador | pulso de 1 U + elevador 3 U | ✅ Rápida. É a melhor rota para quem investigou. |
| **B. Túnel de serviço** | O robô abre a válvula V-3, depois a bomba fica ligada 12 min. Hellem desce pela escada de serviço. | 14 min (sai direto na oficina da RK-7, **sem elevador**) | bomba 3 U por 12 min | ✅ Não depende da ponte. Usa o robô e a energia. |
| **C. Rota longa** | Decidir **até ~03:38**. Guiar Hellem pela CAM-02, desviando do portão acorrentado pelo viaduto. | 30 min (40 se ela tentar o portão) + elevador | elevador 3 U | ✅ Não precisa investigar a ponte, mas o tempo é apertado e some se o jogador demorar. |
| **✗ Armadilha: pista** | Abrir o portão da pista. | — | pulso de 1 U | ❌ O vão P1–P2 desaba com Hellem no meio. |

**Hellem tem vontade própria (pressão que vem da personagem, não de monstro):**
- **Até 03:40** ela espera instruções.
- **Sem plano às 03:40**:
  - confiança ≥ 50: ela concede mais 10 minutos;
  - confiança < 50: ela sai sozinha pela rota longa, sem guia. Tenta o portão acorrentado, perde 10 min e provavelmente é pega pelo Eco.
- **Prazo absoluto às 03:50:** ela sai sozinha mesmo com confiança alta.
- Ela **nunca** atravessa a pista sozinha, porque o portão está travado. A armadilha é sempre uma ação do jogador.

**Argumentos (o pilar "Decidir"):** quando o jogador afirma algo que contradiz o que Hellem acredita, ela pergunta _"Como você sabe?"_. As respostas disponíveis são **as evidências que o jogador descobriu** (sinais no Quadro), mais _"Confie em mim"_.

| Afirmação | Evidências que convencem Hellem | "Confie em mim" |
|---|---|---|
| "A pista vai cair" | S03, S08, S09, S10 | funciona se confiança ≥ 40 (−10 de confiança) |
| "A passarela é segura" | S04, S10, S11 (S12 convence, mas ela estranha: _"Essa voz… é a sua?"_) | funciona se confiança ≥ 60 (−10) |
| "Volte pelo pátio" | S07 (o vagão e o portão provam que você está vendo) | sempre funciona, mas ela reclama do tempo |
| "Desça pelo túnel" | S06 (ela mesma viu a água) + bomba ligada (ela ouve o motor) | funciona se confiança ≥ 40 |

Mostrar o boletim (S01) como prova de que a pista é segura **também convence**. A armadilha é convincente porque as provas fracas também funcionam.

### 6.1 Revisão após o Playtest 01 (12/10/2026)

As regras abaixo **substituem** o que estiver em conflito acima. O motivo está em `PLAYTEST_01.md`.

**Primeiro duvidar da pista.** Enquanto Hellem confia na pista, ela recusa qualquer outra rota ("Primeiro me dá um motivo"). Convencê-la é a opção "A PISTA NÃO É SEGURA" no rádio, e o argumento precisa de evidência:

| Argumento | Ela aceita se… | Senão, responde… |
|---|---|---|
| S03 (VS-N1) | o jogador abriu os metadados do S01 (o boletim depende da CAM-01), **ou** tem I1/I2 (câmera congelada) | "Dois contra um." |
| I1 / I2 (câmera congelada) | também tem S03 | "A câmera mostra imagem velha; isso não quer dizer que a ponte quebrou." |
| S08 (fita), S09 (registro local), S10 (robô viu a trinca) | sempre | — |
| S12 (fita TX) | sempre (ela estranha a voz) | — |
| "Confie em mim" | confiança ≥ 70 (custa 10) | — |
| Qualquer outro | — | "Isso não me diz nada sobre a pista." (−3 de confiança) |

Depois que ela duvida: as rotas da seção 6 funcionam como antes, a pista é recusada e abrir o portão da pista não a faz atravessar. A armadilha só pega quem não investigou.

**Deduções no Quadro (ANALISAR um conflito):**

| ID | Conflito | Exige | Conclusão |
|---|---|---|---|
| S14 | (novo sinal) quadro da rede da cidade, na sala de Energia | ler o quadro | Setor N2 sem energia desde D1 23:48; postes **apagados** |
| I1 | postes da ponte: acesos (S02) × apagados (S14) | S02 + S14 | A CAM-01 é um quadro congelado |
| I2 | clima: seco (S02) × chuva (S06 ou S07) | S02 + (S06 ou S07) | A CAM-01 é um quadro congelado |

Analisar o conflito da própria pista (intacta × comprometida) não conclui nada: as fontes discordam e é preciso descobrir qual está errada.

**Provar a passarela (iteração 3):**
- O livro de obras (S11) e o mapa (S05) **não bastam**. A resposta de Hellem é "Um papel do ano passado contra a placa que está na minha frente?".
- O que vale é uma prova de hoje:
  - **S04:** o extensômetro SG-N2 (2 U, 4 min de aquecimento, e depois precisa ser desligado para caber o pulso do portão);
  - **S10:** o robô na janela de inspeção;
  - **S12:** a fita TX.
- Isso põe a gestão de energia e o robô no caminho da rota mais rápida.

**Fita CAM-02 · D3 02:05–02:15** (Arquivo, 3 min, precisa do deck): sinal **S15**.
- Hellem atravessa o pátio olhando para trás.
- 40 s depois, uma segunda figura cruza o mesmo trajeto, com 94% de correspondência na análise de passada.
- Vale como argumento para a rota longa e é a semente do "alguém que anda igual a ela" (desfecho da rota longa).

**Ritmo e controles:**
- **Paciência:** Hellem reclama às 03:25, decide às 03:35 (confiança ≥ 50 dá mais dez minutos) e sai sozinha às 03:45.
- **Durante a caminhada:** o tempo corre 4×. Hellem fala no meio de cada trecho, avisa quando para num requisito (portão, elevador, água) e, depois que chega, o tempo acelera até o Eco.
- **Comandos de campo na Sala de Rádio:** portões, elevador, bomba e SG-N2, com o mesmo orçamento de 12 U.

### 6.2 Revisão após o Playtest 02 (14/10/2026)

Substitui o que estiver em conflito acima. Motivo em `PLAYTEST_02.md` (itens 3, 4, 5, 7 e 8).

- **O plano de Hellem é dito:** logo depois de pedir o portão, ela diz que vai pela pista e pelo elevador da Linha Norte (`m01.mara.plan`).
- **"Volte pelo pátio"** (rota longa) exige prova, como as outras:
  - S07 (CAM-02), S15 (fita) **e o mapa S05** ("portão oeste aberto") convencem. Com o mapa ela vai confiando no portão; se ninguém a avisar da corrente, perde os 10 min.
  - "Confie em mim" só com confiança ≥ 60 (−10).
  - Sem argumento ou com confiança baixa, ela diz o que quer ver: a câmera do pátio ou o mapa.
- **"Avisar: portão acorrentado"** só aparece depois que o jogador **leu** no Quadro um cartão que diz isso (S07 ou S15 em foco por 1,5 s, ou com os metadados abertos). A CAM-02 mostra o portão oeste aceso por um poste, ao sul do vagão tombado, com a corrente galvanizada enrolada nas duas folhas e o cadeado (com o zoom do banco de câmeras dá para ver que é corrente); o botão continua dependendo do cartão lido.
- **Sintonia:** Hellem só é ouvida em 147,30, e só ouve o operador nessa frequência.
  - Fora dela, a fala chega em pedaços (perto da frequência) ou nem chega. O registro diz onde ela está chamando, e um aviso na tela manda sintonizar.
  - De volta a 147,30, ela repete as duas últimas falas perdidas. Nada se perde de vez.
  - Uma resposta enviada fora da frequência não chega e não conta como tentada.
- **Quadro:** ao lado de cada afirmação aparece "(N fontes independentes)", com uma linha explicando a contagem. O manual (página 3) explica o mesmo.

## 7. Energia

**Gerador:** 12 U de capacidade instantânea. Se a demanda passar disso, **o disjuntor geral desarma**: tudo apaga por 30 s, a linha com Hellem cai e é preciso rearmar na Sala de Energia, caminhando até lá no escuro.

| Carga | U | Notas |
|---|---|---|
| Transmissor de rádio | 3 | Sem ele, não há contato com Hellem |
| Ventilação | 2 | Pode desligar por até 10 min. Depois religa sozinha **com prioridade** e derruba a última carga ligada. |
| Iluminação da estação | 1 | Desligada, só sobra a lanterna |
| CAM-01, CAM-02, CAM-03 | 1 cada | Liga e desliga por câmera |
| Quadro de Sinais e mesa de mapa | 1 | |
| **Base com tudo ligado** | **10** | **Sobram 2 U** |
| Extensômetro SG-N2 | 2 | 4 min de aquecimento antes da primeira leitura |
| Bomba do túnel | 3 | Precisa de 12 min acumulados com a V-3 aberta. Desligada, a água volta (perde 1 min de progresso a cada 2 min). |
| Portão da passarela / da pista | 1 (pulso de 1 min) | Destrava e fica destravado |
| Elevador da Linha Norte | 3 por 3 min | Hellem precisa dele nas rotas A e C |
| Deck de fita (Arquivo) | 1 enquanto toca | |
| Carregador do robô | 1 | Só com o robô na doca |

**Escolhas típicas:**
- Ligar a bomba (3 U) com 2 U livres obriga a desligar algo: duas câmeras, ou a luz e uma câmera.
- O elevador no fim (3 U) exige liberar espaço: se a bomba ou o SG-N2 ainda estiverem ligados, é hora de apagar a luz da estação e trabalhar de lanterna.
- Com a bomba ligada, o VS-N1 vira ruído. Quem não leu o sensor antes perde essa prova.

## 8. O robô

O robô de manutenção fica na oficina da RK-7 e sai pela escotilha para o túnel de serviço. A área externa é pequena: cerca de 120 m de túnel, uma câmara de válvula e um trecho alagado.

| Elemento | Detalhe |
|---|---|
| Controle | Console da oficina. A visão é a câmera do robô numa CRT, com modo de foco em tela cheia, controle de tanque e farol. |
| Bateria | 100% → 0% em ~12 min de uso. O farol gasta mais. Recarrega na doca (1 U). |
| Sinal | Cai com a distância e com curvas no túnel. Sinal baixo traz atraso de comando (até 0,8 s), ruído e quadros perdidos. Sem sinal, o robô para e espera; um botão de "retorno" o traz de volta pelo caminho gravado. |
| Água | Não atravessa o trecho alagado: aparece um aviso de nível no feed e a tração patina. |
| Pontos de interesse | **Válvula V-3:** abre com o braço girando o volante, o que exige alinhar a câmera. **Caixa de junção do VS-N1:** conectar baixa o S09. **Janela de inspeção:** de lá se veem o pilar P2 trincado e os W1/W2 inteiros (S10). |

## 9. Linha do tempo (horário da missão)

**Relógio:** o tempo corre em tempo real comprimido (**1 s real = 2 s de jogo**). Algumas ações saltam tempo: recuperar a fita leva 6 min, a fita TX 4 min e o aquecimento do SG-N2 4 min. Os valores ficam em dados e são ajustáveis.

| Hora | Evento |
|---|---|
| 03:00 | O jogador assume o console. Boletim S01 no ar. Tutorial: sintonizar a frequência. |
| 03:02 | Primeiro contato com Hellem (sinal fraco, ela pede identificação). |
| 03:06 | Hellem pede para abrir o portão da pista. |
| 03:24 | Anomalia da CAM-03 (20 s). |
| 03:30 | Boletim S01 se repete. |
| 03:38 | Último momento viável para começar a rota longa. |
| 03:40 | Prazo de paciência de Hellem (seção 6). |
| 03:50 | Hellem sai sozinha se não houver plano. |
| 04:00 | Boletim S01 se repete. Hellem pergunta pelo Eco. |
| **04:12** | **O Eco:** 3 min sem sinal, luzes piscando. Hellem precisa estar no subsolo (elevador descido ou túnel). |
| 04:15 | Desfecho e cena final. |

## 10. Desfechos

| Desfecho | Condição | O que acontece |
|---|---|---|
| **Travessia** | Rota A ou B, Hellem no subsolo antes das 04:12 | Hellem chega. Com confiança ≥ 60, entrega o **gravador** com registros da evacuação (gancho para o capítulo 2). |
| **Rota longa** | Rota C concluída a tempo | Hellem chega exausta. Diz que viu alguém no pátio que "andava igual a ela". Gravador entregue se confiança ≥ 60. |
| **Ferida** | Pista aberta com Hellem | A ponte cede. **40 s de silêncio total no rádio** (o "dead air" do título). Depois, a respiração dela: caiu no canal e se arrastou até a margem oeste, ferida. Perde o gravador. Se ainda der tempo, segue para a Linha Norte, mais devagar. |
| **Silêncio** | Hellem ao ar livre às 04:12 | O Eco corta tudo. Quando o sinal volta, só estática. Último fragmento: _"…estou vendo a estação… mas não é a…"_. Cartela: "Hellem não respondeu até o amanhecer." |

**Cena final (todos os desfechos):** às 04:12, com o Eco, o console de rádio recebe uma transmissão na **voz do operador**:
- Se o jogador ainda não ouviu a fita S12, é ela que toca.
- Se já ouviu, toca um fragmento novo: _"…se você está ouvindo isto, já aconteceu de novo."_

**Variáveis guardadas para o resto da campanha:**
- desfecho, confiança final e gravador entregue (sim/não);
- fita S12 ouvida, anomalia da CAM-03 vista, energia gasta.

## 11. Falas de Hellem (rascunho, PT-BR)

O tom é cansado, prático e desconfiado sem ser hostil. Ela é engenheira de manutenção da rede elétrica (isso vai importar no capítulo 2).

| Chave | Momento | Fala |
|---|---|---|
| `m01.mara.contact_1` | 03:02 | "…alguém? Qualquer estação. Aqui é… meu nome é Hellem. Se tiver alguém ouvindo, fala qualquer coisa." |
| `m01.mara.contact_2` | ao responder | "Meu Deus. Uma voz. Quem é você? De onde está transmitindo?" |
| `m01.mara.where` | | "Estou na cabine de pedágio da Ponte Norte, lado leste. Choveu a noite toda." |
| `m01.mara.ask_gate` | 03:06 | "O boletim da Defesa Civil diz que a ponte está livre. Tem um portão travado na pista. Você consegue abrir daí?" |
| `m01.mara.how_know` | ao contradizer | "Como você sabe? Você está vendo alguma coisa que eu não estou?" |
| `m01.mara.trust_me_ok` | "Confie em mim", aceito | "…Tá. Não sei por quê, mas tá." |
| `m01.mara.trust_me_no` | "Confie em mim", recusado | "Não. Eu preciso de mais do que isso." |
| `m01.mara.map_says` | passarela | "A passarela? Tem uma placa enorme aqui: 'interditada'." |
| `m01.mara.voice_q` | ao citar S12 | "Essa gravação… essa voz é a sua. Quando você gravou isso?" |
| `m01.mara.wagon` | | "Quando passei pelo pátio, tinha um vagão tombado no meio da via." |
| `m01.mara.tunnel_water` | | "O túnel de serviço? Olhei pela grade. Está cheio d'água." |
| `m01.mara.hears_pump` | bomba ligada | "Estou ouvindo um motor lá embaixo. Foi você?" |
| `m01.mara.impatient` | 03:35 | "Eu não posso ficar parada aqui muito tempo." |
| `m01.mara.extend` | 03:40, confiança ≥ 50 | "Dez minutos. Depois eu vou, com ou sem você." |
| `m01.mara.leaves` | 03:40/03:50 | "Vou voltar pelo pátio. Se puder me ajudar, me ajuda." |
| `m01.mara.followed` | rota longa | "Tem alguém atrás de mim. Não… parou quando eu parei." |
| `m01.mara.echo_q` | 04:00 | "Às quatro e doze o rádio morre, toda noite. Você sabe o que é isso?" |
| `m01.mara.walkway_go` | rota A | "Estou na passarela. Está balançando… não, sou eu que estou tremendo." |
| `m01.mara.tunnel_go` | rota B | "A água baixou. Estou descendo. Fala comigo enquanto eu ando." |
| `m01.mara.collapse` | armadilha | "Está tudo— [estrondo]" → 40 s de silêncio → "…estou viva. Estou na água… estou viva." |
| `m01.mara.arrive` | Travessia | "Estou vendo uma porta com 'RK-7' pintado. É aqui?" |
| `m01.mara.recorder` | confiança ≥ 60 | "Eu trouxe uma coisa. Gravei tudo desde a evacuação. Acho que você precisa ouvir." |
| `m01.mara.last` | Silêncio | "…estou vendo a estação… mas não é a…" |

**Respostas do jogador:** escolhas curtas na CRT do console, ditas apertando o botão do microfone. Todas também viram chaves em `data/i18n/`.

## 12. Ritmo esperado (primeira jogada)

1. **0–5 min:** chegar ao console, sintonizar, primeiro contato. O Quadro de Sinais recebe o boletim.
2. **5–15 min:** câmeras, mapa e sensor. Primeiro conflito no Quadro (pista intacta × comprometida).
3. **15–30 min:** investigar. Escolher entre a Sala de Energia, o Arquivo ou o robô. Cada caminho custa tempo ou energia.
4. **30–40 min:** decidir, convencer Hellem, gerenciar a energia para a travessia e o elevador, e atravessar o Eco.

**Rejogabilidade:** 3 rotas viáveis, 4 desfechos, evidências diferentes a cada jogada e Hellem reagindo à confiança.

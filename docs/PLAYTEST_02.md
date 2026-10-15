# PLAYTEST 02 — primeiro jogador humano e uma partida "como pessoa"

_13/10/2026. Duas fontes:_
- **O Allan jogou de verdade** as noites 1 e 2 (registros do `PlaytestLog`, lidos com `tools/playtest_report.py`).
- **O Claude jogou a noite 1 como um jogador novo**, pelo `dev/human_play.gd`: teclado e mouse simulados pelo mesmo caminho do jogador, em velocidade humana, decidindo só pelo que estava na tela. Isso ocorreu numa cópia do projeto com pasta de dados própria (sem nome, sem campanha, sem dicas vistas), com todo quadro gravado (15.380 quadros, 512 s de jogo) e analisado.

## O que o Allan viveu

**Noite 1** (19 min): atendeu às 03:07. Propôs a rota longa com o mapa, contestou com o relato da Hellem, propôs a passarela com "confie em mim"; nada a convenceu. Às 03:15 **propôs a pista usando o sensor que diz que a pista está comprometida** e abriu o portão. A Hellem atravessou e chegou **ferida** (pior desfecho). Perdeu o evento da CAM-03 por segundos.

**Noite 2** (35 min, largada às 02:35):
- achou K0, K1, K5 e K8, mas não o K3 (a planta elétrica no arquivo);
- clicou ANALISAR 4 vezes em 1 s e de novo 4 vezes em 3 s, sem resposta visível;
- tentou religar o disjuntor 4 vezes seguidas enquanto ele estava bloqueado, sem aviso;
- ligou e desligou gerador, alimentadores e K várias vezes;
- dirigiu o robô até a janela de inspeção e a VS-N1, repetindo interações;
- **saiu para o menu** sem fechar a noite.

**Bug que só o registro revelou:** 2.991 intenções `signal.observe` recusadas ("unknown_signal") na noite 2, uma a cada ~1,4 s: o painel de sensores pedia S03/S04, que são da noite 1.

## Por que a noite 2 parou (achado na partida da noite 2)

A cadeia da noite 2 é: K1 (amperímetro) → K0 (planta elétrica) + **K2 (registrador de carga)** → ANALISAR "alimentadores" no Quadro → K3. O registrador só registra o K2 depois de **60 s de jogo seguidos em foco (30 s reais, medido)**, sem nenhum sinal de progresso. O Allan entrou nele cinco vezes, por 15, 17, 9, 6 e 5 s. Nunca teve o K2, então nunca o K3, e a noite não andou. Além disso, a planta elétrica dá o K0, mas o objetivo ("leia a planta... e depois ANALISE") não diz o que procurar no registrador nem marca o que já foi feito. **Corrigido em 14/10:** o K2 vem ao ver um salto da 3ª pena (ou 12 s reais lendo o papel, somados entre visitas, quando um salto já está desenhado; os cinco olhares do Allan dariam o K2 no primeiro). O papel pergunta "PENA 3: ???" e, em foco, mostra "OBSERVANDO A PENA 3" com a contagem até o próximo salto. O objetivo lista os passos e marca `[✓]` o que já foi feito. O K8 pelas câmeras não exige mais o registrador ligado (outra trava silenciosa da mesma cadeia).

Outros achados da noite 2:
- **A abertura** diz que a Hellem "cochila em pé perto da mesa do mapa", mas ela está sentada ao lado do registrador. **Corrigido em 14/10:** o texto da abertura (m02.intro, PT-BR e EN) passou a "sentada e quase cochilando na cadeira perto da mesa do mapa", que é onde ela de fato se senta (a cadeira ao lado da mesa do mapa, não o registrador).
- **Tela preta contra a parede, também sem lanterna.**
  - A causa é a **iluminação**, não a câmera dentro da parede (medido pela sessão do jogador; corrigindo o diagnóstico anterior, que tinha tomado a caixa da malha pela face da parede).
  - Nesse trecho do corredor nenhuma luz chega à parede e o ambiente da estação é 0,02, por isso os pixels ficam exatamente em 0. Com a lanterna, a mesma parede aparece.
  - Ficou feita uma guarda: a câmera agora para a 0,20 m da parede (antes, 0,09 m).
  - **Decisão do Allan:** subir a luz ambiente (0,02 → ~0,05) para a tela nunca ficar 100% preta, sabendo que isso muda o visual da estação inteira.
- **No menu em 1280×720**, com "Continuar" e "Créditos", o "SAIR" encosta no rodapé "De turno".

## O que a partida "como pessoa" achou (noite 1, desfecho A ROTA LONGA)

### Enigma e clareza (o mais importante)
1. **A marca "✗ (já tentou)" engana na jogada certa.** Depois de uma contestação recusada com o sensor S03, o menu de argumentos o marca como tentado e o apaga. Ao abrir os metadados do boletim (S01 depende de S02/S05, a câmera), o S03 **passa a vencer** (`routes.json` exige `inspected: S01`), mas a marca continua dizendo que falhou. Foi aí, provavelmente, que o Allan desistiu.
2. **As listas do rádio mudam de lugar.** Quando uma marca quebra em duas linhas, todos os itens abaixo descem. Quando "A PISTA NÃO É SEGURA" some, "PROPOR" sobe e o clique antigo cai em "AGUARDAR" (tempo 12×). Foram 3 cliques errados e −9 de confiança.
3. **"(independente 1)"** no quadro é um jargão nunca explicado, e é dele que depende a regra "dois contra um". **Corrigido em 14/10:** o cartão agora diz "(1 fonte independente)" / "(2 fontes independentes)" e, embaixo das afirmações, uma linha explica: quantos cartões dizem a mesma coisa sem um copiar o outro, e que um cartão que depende de outro (ABRIR METADADOS) conta como um só. A página 3 do manual explica o mesmo.
4. **A Hellem nunca diz por onde pretende ir**; só a opção "A PISTA NÃO É SEGURA" sugere que é pela pista. **Corrigido em 14/10:** logo depois de pedir o portão, ela diz o plano (`m01.mara.plan`): atravessar pela pista e pegar o elevador da Linha Norte.
5. **O mapa oficial não vale como prova para a rota longa**, embora diga que o portão do pátio está aberto. A recusa ("você está vendo alguma coisa?") aponta para a câmera; é justo, mas estranho. "Confie em mim" sempre funciona para a rota longa, e isso é impossível de descobrir. **Corrigido em 14/10:** o mapa (S05) agora convence (ela vai confiando no "portão aberto" e perde os 10 min se ninguém a avisar da corrente); "confie em mim" na rota longa exige confiança ≥ 60; sem argumento ou sem confiança ela diz o que quer ver ("a câmera do pátio, o mapa").
6. **Ao aceitar uma rota com prova, a Hellem fica muda.** Só "confie em mim" tem fala de aceite.
7. **O botão "AVISAR: PORTÃO ACORRENTADO"** entrega uma descoberta que, em 720p, não se vê na CAM-02. **Corrigido em 14/10:** a corrente não aparece na CAM-02 nem com zoom (o portão fica atrás do vagão tombado; conferido em captura). O botão só aparece depois que o jogador lê no Quadro um cartão que diz isso (S07 ou S15 aberto em foco por 1,5 s, ou com os metadados abertos). **Corrente visível em 15/10:** o portão oeste agora fica ao sul do vagão, na frente da câmera. A câmera foi para o poste perto da via, a 4,6 m de altura e a uns 8 m do portão, e um poste novo ilumina o portão. O portão do Meshy, que tinha tela opaca e um cadeado próprio, deu lugar a duas folhas de tubo galvanizado com tela de alambrado vazada, presas aos postes da cerca. A corrente é galvanizada e montada elo por elo (`scripts/city/gate_chain.gd`, testada em `tests/unit/test_gate_chain.gd`): dá duas voltas e meia nas duas folhas, tem cadeado e a ponta solta pendurada. No vídeo, com zoom, ela aparece como uma faixa clara enrolada no encontro das folhas, com o cadeado embaixo. A Hellem anda no próprio passo, sobe as passagens de nível dos trilhos, para no portão e volta rumo ao viaduto, na fita e ao vivo. O vagão, a via principal e a passarela continuam no quadro.
8. **A sintonia não importa:** as falas da Hellem chegam com o rádio em 149,30, "SINAL ........". **Corrigido em 14/10:** depois do contato, a Hellem só é ouvida (e só ouve) em 147,30. Fora dela, a fala chega em pedaços perto da frequência, ou nem chega; o registro diz "Hellem chamando em 147,30 MHz: fora de sintonia" e um aviso na tela manda sintonizar. De volta a 147,30, ela repete as duas últimas falas perdidas (nada se perde de vez). Uma resposta enviada fora da frequência não chega, não conta como tentada e o registro diz por quê.

### Ritmo
9. **O evento da CAM-03** (o carimbo do futuro, ponto alto da noite) dura 20 s de jogo às 03:24, com a Hellem andando e o tempo a 4×: são **~2,5 s reais**, sem aviso. O Allan e o Claude o perderam. A rede de segurança ("LOG R5: 1 ALERTA" no quadro) funciona, mas é uma etiqueta pequena.
10. **Depois do Eco**, o objetivo continua "Espere o Eco às 04:12" e os 3 min finais (~90 s reais) só aceleram dentro de um console.

### Bugs
11. **Anotações de turno ilegíveis em frente ao rádio:** a colisão do rádio ficava 46 cm acima da bancada. **Corrigido** (8771c8f); as telas do rádio também respondiam mal pelo mesmo motivo.
12. **Pausa automática disparava nas gravações** (`--write-movie` não aparece em `get_cmdline_args`). **Corrigido** (41f926b, `OS.has_feature("movie")`).
13. **Lanterna contra a parede:** a 0,3 m, a tela ficava preta (a lente atravessava a parede). **Corrigido** pela outra sessão.
14. **Um quadro cinza liso** pisca entre o menu e a cartela do capítulo (cor de fundo padrão 0,3). Correção: `default_clear_color` preto.
15. **Relatório do fim errado:** "rota_longa" serve tanto para "você a convenceu e guiou" quanto para "ela desistiu e foi sozinha", e o relatório sempre diz a segunda.
16. **O fone sobre a bancada encosta na prancheta** e deve atravessá-la quando ela é levantada.

### Interface em 1280×720 (perto do Steam Deck)
17. **Os avisos do centro** ("NOVO SINAL", "CONFLITO") se desenham **por cima do objetivo**: as letras se cruzam e nenhum dos dois se lê.
18. **O objetivo do canto se desenha por cima da folha** de documento. **Corrigido em 15/10:** debaixo de uma folha ele já se escondia; num console, ele agora vira uma linha só, menor, no canto de cima à direita, longe do título do Quadro e do cartão "147,30" do rádio, em 1280×720 e 1920×1080 (PLAYTEST 03, problema 6).
19. **Os carimbos de hora nas imagens das câmeras** só se leem com zoom (o clique na tela amplia; isso funciona).
20. **Na mesa do mapa, os rótulos se sobrepõem** perto da cabeceira leste.
21. **Na diálogo de objetivo do primeiro início**, o botão já selecionado é "Não, obrigado".

### Arte
22. **O gráfico do registrador:** as barras duplas, vermelha e azul, saem do papel para a moldura. **Verificado em 14/10:** já não se reproduz. As penas (verde, âmbar, azul) e os traços ficam dentro do papel verde, com folga até a moldura do CRT (captura `dev/out/fin/recorder_edge.png`); resolvido pelos commits de 13/10 do gráfico do registrador (a tinta fica no papel).
23. **A lanterna acesa no modo de foco** faz um clarão no meio do quadro de sinais. **Verificado em 14/10:** já não se reproduz. Com a lanterna ligada em foco no quadro, a cortiça fica iluminada por igual, sem clarão no meio (captura `dev/out/fin/board_torch.png`); resolvido pelo feixe mais fraco no console (commit c2087f9).
24. **No canto da sala de energia**, as faixas de pintura das duas paredes ficam em alturas diferentes. **Corrigido em 14/10:** a face da parede sul do corredor passou a ser revestida sala por sala (`StationBuilder.lining`): a sala de energia ganha o próprio bloco e a faixa vermelha, a oficina a cinza-esverdeada, então no canto a faixa não encontra mais a verde do corredor (capturas `dev/out/fin/power_nw2.png`, `power_n2.png`). Landou no commit 7b46394.
25. **As áreas de interação são pequenas:** o registrador só responde mirando na tela dele. **Corrigido em 14/10:** a área do registrador passou a cobrir o aparelho inteiro (monitor + gabinete, de 0,5 m até acima da tela), não só o monitor; ele fica sozinho no canto da sala do rádio, sem vizinhos para sobrepor. Landou no commit 7b46394.

## Correções físicas/visuais da estação (14/10)

- **A cadeira da sala do rádio não tinha colisão** (o jogador a atravessava). Ganhou uma forma sólida (um bloco sobre as pernas até o assento e a encosta como laje), medida da malha, que fica sob as linhas olho→bancada, então o rádio e as anotações ainda respondem por trás dela (captura `dev/out/fin/radio_room.png`). Landou no commit 7b46394.
- **As anotações de turno (prancheta) sobem sem mão (itens 2 e 16):** **ainda aberto.** A parte do item 16 (o fone encostava na prancheta) já estava resolvida pelo commit 8ce65f4. A mão que segura a prancheta foi tentada (braços IK do operador agarrando a presilha), mas o `inspetor-acabamento` reprovou (a mão aparece do nada sem alcance, os dedos atravessam a presilha, o antebraço cortado no cotovelo aparece oco, sem sombra, o aviso "[E] Usar o rádio" fica na tela, corte seco para a cartela) e a mudança quebrava testes do leitor de documentos. Foi revertida. Precisa do sistema de pega com alcance, fecho de dedos com teste de contato, e troca suave para a cartela, verificado quadro a quadro, antes de voltar.

### O que funcionou
- **O quadro de sinais** com fios e conflitos, os metadados ("Depende de: S02, S05") e a fala "se o boletim só repete a câmera, é o seu sensor contra uma foto". **É o coração do jogo e funciona.**
- **A mesa do mapa:** clicar numa rota mostra o que ela exige.
- **O zoom das câmeras com um clique.**
- **A tela de energia** diz claramente onde cortar carga.
- **As falas da Hellem no caminho** ("passos que param quando eu paro").
- **O gancho do fim** ("alguém que andava exatamente como ela").

## Ferramenta

`dev/human_play.gd` (ver o cabeçalho): roda o jogo sem argumentos (como para um jogador), espera lotes de ações em `res://dev/out/play/cmd_<n>.txt` e devolve `step_<n>.png` + `done_<n>.json` (posição, console, objetivo, falas, sinais). Para não tocar nos saves do Allan, rode numa cópia por clonagem APFS com `override.cfg` (`application/config/use_custom_user_dir=true`, `custom_user_dir_name="DEAD AIR humanplay"`). O vídeo (`--write-movie`) pode ser varrido com o script de quadros (preto, saltos, um quadro diferente dos vizinhos).

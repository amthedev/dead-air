# Padrão de acabamento — DEAD AIR

_Pedido do Allan (13/10/2026): "não olhar só uma ação, olhar as outras"; "não abrir exceções só porque uma coisa está bonita"; "tudo que tem animação, quando faz uma ação, tem que ser realista". A meta visual é o nível de jogos como Lies of P._

Este é o padrão que toda mudança visual, de animação ou de física tem de cumprir antes de ir para commit. O agente `inspetor-acabamento` (`.claude/agents/inspetor-acabamento.md`) aplica este documento. As duas sessões que trabalham no projeto o chamam ao terminar qualquer coisa que se mexa ou apareça na tela.

## 1. Como olhar

1. **A ação inteira, quadro a quadro.**
   - Grave (Movie Maker, `tools/trailer_record.sh` ou `--write-movie`) ou capture em passos de **0,1 a 0,2 s**: antes, durante e depois da ação.
   - Uma única captura no momento "bonito" não vale.
2. **Pelo menos dois pontos de vista:**
   - o que o jogador vê (primeira pessoa, câmera do robô, CCTV);
   - um close externo do **ponto de contato** (mão, garra, pé, ponta da ferramenta), em recorte ampliado.
3. **Na luz do jogo.** Nunca só com luz de estúdio. Confira com a lanterna, no escuro, e na visão noturna, se ela existir ali.
4. **Os estados vizinhos.** O que vem antes e o que vem depois da ação, o mesmo objeto depois de salvar e carregar, e o capítulo seguinte, se o estado passa de uma noite para outra.
5. **Sem exceção por beleza.** Um defeito num quadro bonito continua sendo defeito. "Quase encaixa" é "não encaixa".

## 2. O que tem de estar certo

### Contato e pegada
- A mão, a garra ou a ferramenta **toca** o objeto: nem afastada mais de 1 cm, nem atravessando.
- O objeto segurado acompanha a mão, orientado como uma pessoa o seguraria. Dedos ou garras **fechados em volta**, sem flutuar ao lado.
- **Fonte de luz com corpo:**
  - lanterna é uma lanterna na mão, com a luz saindo da lente dela;
  - lâmpada tem vidro aceso;
  - faísca nasce na ponta do maçarico.

### Tempo e causa
- O efeito só começa quando a causa acontece:
  - a faísca, quando a chama toca a solda;
  - o volante gira quando a garra o puxa;
  - o som sai no quadro do contato.
- Nada termina antes da ação: a fita só some da mesa quando a garra a fecha, e a porta só abre depois do último ponto de solda.
- Transições sem estalo: entrada e saída de clipes misturadas, sem pose saltando.

### Peso e física
- Começo e fim com aceleração. Nada parte nem para instantaneamente, a não ser que bata em algo.
- Resistência aparente: girar um volante emperrado é mais lento no início e tem um tranco quando cede. Puxar uma alavanca pesada pede o corpo, não só o pulso.
- Objetos soltos caem, assentam e não atravessam o chão. Cabos e correntes balançam.

### Colisão
- Nenhuma malha atravessa outra: corpo, roupa e mochila contra parede e móvel; braço do robô contra parede e casco; porta contra batente.
- Pés plantados: sem escorregar no chão nem flutuar. Quem senta, apoia no assento.

### Olhar e intenção
- A cabeça e os olhos de quem age olham para o que fazem.
- A câmera de quem opera (robô, jogador em foco) enquadra a ação.

### Imagem
- Sem estouro branco, sem mancha preta sem forma, sem cintilação, sem z-fighting e sem serrilhado de sombra perto da câmera.
- Escala real em metros; texto legível à distância em que o jogador o lê.
- Material com aspecto físico (rugosidade, desgaste e reflexo coerentes): nada de "massinha" nem plástico liso.

## 3. Como relatar

Cada defeito vira uma linha com:
- **onde**: cena, ação e segundo;
- **o que está errado**, em uma frase;
- **evidência**: o caminho do recorte em `dev/out/acabamento/`;
- **gravidade**:
  - **quebra**: atravessa, flutua, some, aparece fora de hora;
  - **falso**: sem peso, sem contato, tempo errado;
  - **acabamento**: luz, material, texto;
- **dono**: sessão do robô e túnel, ou sessão da Hellem, operador, cidade, UI e história;
- **correção sugerida**, com o arquivo e a função prováveis.

Só se escreve "aprovado" para uma ação com evidência de cada item da seção 2 que se aplica a ela.

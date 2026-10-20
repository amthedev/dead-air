# STATUS — DEAD AIR

_Atualize este arquivo ao fim de cada bloco de trabalho. Uma sessão nova deve conseguir continuar só a partir dele._

## 19/10/2026 — o botão "Atualizar" atualiza de verdade (pedido do Allan)

- **O defeito:** o aviso de "atualização disponível" no menu abria a página do itch.io (a página de
  venda) no navegador. Para atualizar, o jogador tinha que sair do jogo, rodar o launcher de novo e
  digitar a senha. A causa: o link publicado em `/api/admin/update` era o da loja e o botão só
  abria esse link — o aviso e a instalação eram coisas separadas.
- **Agora:** o aviso abre uma janela (`scripts/ui/update_dialog.gd`) com a versão que o jogador tem,
  a que está pronta, o que mudou e o tamanho do download. O botão **ATUALIZAR AGORA** entrega a
  sessão ao launcher, o launcher volta, baixa o pacote novo e abre o jogo de novo: **sem sair do
  jogo e sem digitar a senha**.
  - O launcher passa o próprio caminho ao jogo (`--launcher=`) e o deixa também no handoff (no
    Windows a linha de comando não sempre carrega nada, 18/10). O jogo o usa para chamá-lo de volta
    (`ContentPack.start_launcher`: no macOS o `.app`, nos outros sistemas o programa).
  - O handoff (`user://handoff.cfg`) agora carrega o modo (`game`/`launcher`), o PID de quem escreveu
    e o caminho do launcher. O launcher espera o jogo antigo fechar antes de trocar o pacote (no
    Windows o jogo segura o arquivo) e aceita a sessão pelo handoff sem pedir a senha, quando o
    modo é `launcher`.
  - Sem launcher (cópia completa do jogo, o build do editor), o botão abre a página do download,
    como antes.
  - O texto do aviso mudou: "Atualização disponível (2.6) — atualizar".
- **Servidor** (`~/dead-air-dublagem`): `admin_cli.py release <versão> <url do pacote> [--notes] [--size]
  [--sha256] [--page]` publica o pacote e o aviso de uma vez (o `publish` sozinho mudava só o
  aviso, e o `--url` dele é um link a mais, não o botão). Testado contra um servidor local.
- **Para a atualização automática chegar ao PC do jogador** o **launcher novo tem que subir no
  itch.io** (é ele que baixa o pacote) e o pacote novo no servidor (release do GitHub). Com o
  launcher antigo o botão volta a abrir a página.
- Testes: `tests/unit/test_update_flow.gd` (7). Janela vista em captura (`dev/out/update_dialog.png`).
- **Falta:** exportar o launcher novo (presets "Launcher Windows/Linux/macOS") e o pacote novo, e
  publicar (é a parte do Allan: o itch e a release do GitHub são dele).

## 19/10/2026 — versão 2.5 no ar

- **No ar pelo launcher: GitHub release v2.5.** As vozes de rádio no volume das vozes (o "Volume do rádio" agora só mexe no chiado).

## 19/10/2026 — vozes de rádio no volume das vozes

- **Sem voz nenhuma na 2.4 (Allan, MacBook):** o pacote tinha as vozes; o perfil dele estava com Rádio = 0 (e Geral = 5 %). As falas gravadas no rádio tocavam no canal "Radio", o do chiado: zerar o chiado calava a Hellem e o ENSAIO, e o volume das vozes não as alcançava.
- Agora tocam no canal "VoiceRadio" (a mesma banda, saturação e compressor do rádio), que envia para "Voice"; o "Radio" ficou só com o chiado e o burburinho. Rótulos: "Volume do chiado do rádio" e "Volume das vozes (inclusive no rádio)". Teste em `tests/unit/test_voice_buses.gd`.

## 19/10/2026 — versão 2.4 no ar

- **No ar pelo launcher: GitHub release v2.4.** O conserto das vozes "bugadas" (WAV de 24 bits lidos como 8; Hellem e Lucas reimportados limpos) e as dicas reescritas. Quem tinha a 2.3 recebe pelo launcher; as cópias ruins baixadas antes somem na abertura do jogo.

## 19/10/2026 — dicas reescritas

- As 98 linhas de objetivo (`obj.*`, `data/i18n/ui.csv`) em PT e EN, a pedido dos jogadores ("muito secas", "mal formuladas"). Por padrão (dicas sutis) as noites 2–5 só mostravam a linha curta, que apontava sem dizer ("lá embaixo", "o cabo", "Começou."). Agora a curta é uma frase completa com o quê e onde, sem resolver o puzzle; a completa sem construções truncadas, no tom de conversa do guia de estilo pt-BR da Microsoft (caloroso, claro, pronto para ajudar; nada de tradução palavra por palavra). "PROPONHA UMA ROTA" corrigido para o rótulo real do botão, PROPOR UMA ROTA.
- As falas de dica da Hellem (nudges) ficaram: são gravadas pela atriz.

## 19/10/2026 — vozes "bugadas" consertadas

- **Causa:** as tomadas do site são WAV de 24 bits e o leitor do jogo (`VoiceLines._wav_from_bytes`) só lia 8/16: as vozes baixadas pelo VoiceSync tocavam como chiado alto, três vezes mais lentas, por cima das embutidas. No perfil do Allan eram 85 falas da Hellem. Agora lê 24/32 bits (e usa o leitor do Godot primeiro).
- **E o VoiceSync:** apaga já na abertura (sem login) toda cópia baixada de uma fala que o jogo traz tratada, e compara os carimbos com 1 s de folga (o servidor arredonda; a 2.3 baixava tudo de novo por um décimo de milésimo).
- **Hellem refeita** das 178 tomadas do site (a importação anterior comia pausas e cortava fins); Lucas refeito com o mesmo tratamento (chiado por perfil medido em cada tomada, `tools/voice_denoise.py`, volume em duas passadas). `m01.mara.safe` sem voz (legenda; a tomada era só ruído).
- Testes: 617/617 (o de vozes que "dependia deste Mac" falhava por esse bug).

## 19/10/2026 — versão 2.3 no ar

- **No ar pelo launcher: GitHub release v2.3** (8f333e1; `admin_cli content 2.3`, link conferido): a 2.2 mais as aberturas das noites contando a história (por enquanto só com legenda); o manual andando pela estação foi para Pausa > Manual em vídeo.

## 19/10/2026 — versão 2.2 publicada (no lugar da 2.1)

- **No ar pelo launcher: GitHub release v2.2** (sessão PROMPT_MESTRE), com o que seria a 2.1: o desempenho (MetalFX a 0,65 nas telas Retina do Mac, peças pequenas sem sombra própria; +65 % no Alto no M4) e o operador / ENSAIO com a voz do Lucas Gabriel (64 tomadas do site, tratadas; o VoiceSync não baixa por cima de uma voz já tratada). Mais o manual em vídeo andando pela estação e a narração do Allan nas aberturas.
- O release v2.1 existe no GitHub mas o servidor nunca apontou para ele: a 2.2 saiu logo depois, com tudo dele.

## 19/10/2026 — versão 1.9 publicada (sessão PROMPT_MESTRE)

- **No ar pelo launcher (servidor → GitHub release v1.9):**
  - modo leve para AMD antiga (1.5);
  - os dois sustos: fim da noite 1 e da noite 5 (1.7);
  - crises de toda noite (`ignite`/`starve`/`clog`/`dread` nos events.json) (1.7);
  - corte do cabo K como cena (`scripts/station/riser_cut.gd`) (1.8);
  - culpa da Hellem: a prova na gaveta 214, a mentira na noite 3 e a confissão na noite 4 (1.8);
  - clímax no último Eco (1.8);
  - a Hellem com a voz da atriz nas 179 falas e as 15 restantes geradas da voz dela (1.9);
  - o ramo `dificuldade` juntado ao `main` (1.9).
- **Publicar uma versão:**
  1. Exportar o pacote: `$GODOT --headless --path . --export-pack "Linux" builds/content/DeadAir-X.pck`.
  2. Criar o release: `gh release create vX --repo amthedev/dead-air-releases`.
  3. Apontar o servidor: `admin_cli.py content X <url> --size --sha256`.
  - O itch só muda se o launcher mudar.
- **Não juntado:** o ramo `origin/claude/exciting-hypatia-alr7mb` (14/10: acústica por sala). Ele conflita com 8 arquivos centrais e com o áudio refeito depois; fica para a sessão de som refazer.

## Junção das sessões + builds (17/10)

**main = f63ca11.** Juntei o trabalho de todas as sessões paralelas sobre a base play-merge (já testada) e fiz fast-forward de `origin/main` (b49c741 → f63ca11). Suíte **592/592 passando** headless. O que entrou e as incompatibilidades resolvidas:
- **Gerador manual:** desligar no painel exige ir ao gerador e ligar à mão (`start_generator_by_hand`), aí 4 s de recarga antes de voltar a energia (`power_grid.generator_live`, `generator_ready`/`generator_warm`). `SAVE_VERSION` 4→5.
- **Fusíveis caem no chão** com física quando o robô os tira; o robô pega do chão e recoloca (`tunnel_set`).
- **Vozes pelo servidor:** `VoiceSync` baixa as vozes escolhidas pra `user://voice/` depois do login; `voice_lines` lê o `user://` primeiro; menu avisa de atualização (`/api/update`). Autoload `VoiceSync`, `config/version="1.0"`.
- **Nome:** DEAD AIR: LAST TRANSMISSION (menu, trava, créditos, export_presets, project).
- **Créditos de dublagem:** Lucas Gabriel (operador), Virgília (Hellem), VT (Teo), Allan Matheus (voz desconhecida).
- **Aperto de tempo** (Allan): relógio m02 2.0→2.4, m03→2.3, m05→2.2; robot_charger 1→2U em m02/m03. Testes do gravador e do lockout atualizados pro relógio 2.4 (valores derivados da escala).

**Builds gerados** em `/Users/allanmatheus/jogo-play/builds/` (fora do git): Windows (`DeadAir.exe` + `.pck` 1,5 G), Linux (`DeadAir.x86_64` + `.pck`), macOS (`DeadAir.app` 1,7 G). O `.app` do Mac abre e chega ao menu sem erro de script. Templates de export 4.6.2 instalados; presets em `export_presets.cfg`.

**Controle do servidor por API** (Allan, 17/10): `~/dead-air-dublagem/admin_cli.py` controla tudo com a `ADMIN_KEY` (overview, lines, choose, publish, licenses, new-keys). Ver memória `server-admin`.

**Falta (decisão/ação do Allan):** jogar a campanha nos builds; aprovar texto/preço da página do itch; trocar a `ADMIN_KEY` (ficou exposta no chat). Assinatura e publicação no itch são só do Allan.

## Versão 2.7 — fechada para venda (20/10)

**main = esta versão.** O Allan pediu para fechar o jogo e não mexer mais. O que entrou desde a 2.6:
- Manutenção com o corpo (`UpkeepRoom`): 18 galões contados para a semana nas pilhas da porta, carregar, despejar no tanque de dia, largar o vazio, devolver; resto do tambor; filtro tirado, batido com poeira e devolvido; antebraços em 1ª pessoa no serviço.
- Terror: galão TURNO 213 (noite 3), abastecimento por ninguém (noite 4), galão oco no escuro (noite 4), o registro escreve o futuro (noite 5), o que cai do filtro (noites 2 e 3), o duto aberto puxa ar viciado, pedidos de energia (Teo noite 3, Hellem noite 4).
- 666 testes passando; autoplay das 5 noites OK.

**Fica de fora, de propósito:** o ramo `origin/claude/exciting-hypatia-alr7mb` (acústica por sala, sons em arquivo da "foundry"). Ele troca o sistema de som inteiro e conflita com o som do main, que é mais novo. Juntar seria refazer o som; decidido não fazer antes da venda. Está guardado no GitHub.

**Pendências conhecidas (não bloqueiam a venda):** falas novas do Teo e da Hellem (pedidos de energia) sem voz gravada, só legenda; o "resto do tambor" tem acabamento imperfeito (mão longe do galão); quadrados pretos na AMD RX 550 (modo de compatibilidade não feito).

## Fase atual

**Fase 4 — Campanha completa em código: capítulos 1 a 5 jogáveis (3 e 4 já com a arte do Meshy; o 5, "Dead Air", é o final, com os quatro desfechos da `HISTORIA.md` §5).**
- O Portão B foi aprovado pelo Allan sem playtest humano. O Portão C (vertical slice) foi pulado a pedido dele ("depois que terminar começa a fase 4").
- **Nomes:** a Mara agora é **Hellem**; o operador tem o nome que o jogador escolhe (`player/name`, token `{operator}` nos textos).
- **Saldo do Meshy:** total 1556 em 13/10/2026 (conta 1 com a chave nova do Allan; conta 2 = 13). Renovam em 11/11/2026.
- **Acabamento obrigatório** (pedido do Allan, 13/10): antes de cada commit visual, rodar o inspetor de `docs/ACABAMENTO.md`.

## Rodada de revisão para loja (17/10, pedido do Allan: revisores críticos até "pronto para loja")

- Relatórios da 1ª rodada em `docs/revisao/` (R1 visual, R2 mecânicas, R3 design). Corrigido nesta rodada: pó do extintor, bico aberto e mangueira; fogo do painel em línguas de chama; luz de emergência no apagão; vulto como silhueta escura, longe da luz e da Hellem; sons imaginários que não imitam pistas; "reduzir efeitos" no véu e no susto; extintor sem lanterna na mesma mão e sem apagar através da parede; extintores decorativos removidos; lanterna visível no carregador; caneca com café; loops da Hellem sem emenda; quadro de sinais sem texto vazando; "(interfone)" com ela na mesma sala; final Silêncio exige o debate (domínio ≤ 3); afirmações no ritmo do jogador; slide do protocolo de ciclo; coda do final oculto; a outra Hellem na CAM-01 às 03:25; divulgação de IA corrigida (`docs/STEAM.md`) e origem das vozes (`docs/VOZES_ORIGEM.md`).
- Falta a decisão do Allan: aprovar o texto proposto da página (docs/STEAM.md §5), o preço e as vozes em inglês.
- **2ª rodada (17/10):** relatórios `docs/revisao/R2_visual.md`, `R2b_mecanicas.md` e `R3b_design.md` (os três disseram NÃO). Corrigido depois:
  - **Visual:** fogo em shader (línguas de chama) com fuligem e sombra suave; extintor nas mãos (cilindro na mão esquerda pela alça, bico no punho direito, nas mesmas poses do Meshy da lanterna); jato contínuo; facho da lanterna segue a lente olhando para baixo; texto do quadro quebrando dentro do cartão; vulto só contra fundo com alguma luz.
  - **Mecânicas:** noite 5 não fica "resolvida" com afirmação aberta ou por vir; a Hellem não fala dormindo; não "dorme" lá embaixo na Linha K; soltar o B e o religador não esquentam o painel; rádio portátil depois que ela vai embora; "não rearma"; ENSAIO morrendo não ganha força; religar a K desfaz o corte; replay esfria o painel; aviso de painel quente; como usar o extintor.
  - **Design:** objetivos completos de volta no modo "Completas" e na noite 1; o fim da noite 5 lista as peças que faltaram; o rádio diz se o domínio do ENSAIO é forte para voltar pelos cortes; inglês toca a voz em português com legenda; 24 falas que faltavam agora têm voz; dia certo no cartão do fim e na presença da Steam.
- Falta: noite 5 jogada por um humano (o Allan), texto e preço da página (proposta no `R3b_design.md` §3), a pose de beber da Hellem e o pé dela deslizando (médios).
- **3ª rodada (17/10):** relatórios `docs/revisao/R3_visual.md`, `R3_mecanicas.md` e `R3c_design.md` (os três disseram NÃO). Corrigido depois:
  - **Bloqueador:** a Hellem dormindo agora segura só as falas dela (e as provas que vêm delas), não o evento inteiro; a fita da noite 4 chegava a não voltar.
  - **Noite 5:** só a afirmação que o jogador pode provar segura o fim da noite; depois dos cortes, errar ainda sobe o domínio, até 3; uma fala de erro própria para cada afirmação (com voz).
  - **Visual:** uma mangueira por cópia (1ª e 3ª pessoa), sem atravessar as pernas; fogo com 9 chamas encostadas no painel, fuligem desde o começo e luz que se apaga devagar; pó mais contínuo, visível já na boca do bico e na frente das chamas; olhando para baixo, a lanterna desce para o lado e o facho sai da lente; o vulto surge e some aos poucos; cartão do quadro em inglês.
  - **Mecânicas e textos:** o extintor largado nunca cai dentro de um móvel; caixa desligada não tapa a mira; o rádio portátil é ensinado uma vez; a Hellem acelera e freia ao andar; textos sem "voz de homem"; peças da semana dizem como guardar; capa da loja sem a silhueta (dev/out/store, aprovação do Allan).
- **4ª rodada (17/10):** relatórios `docs/revisao/R4_visual.md`, `R4_mecanicas.md` e `R4_design.md` (NÃO, mas sem bloqueador de mecânica). Corrigido depois: lanterna olhando para baixo (o sinal estava invertido; teste novo); prova ainda por achar segura o relógio da noite 5 (a da Hellem só com ela acordada, a do Teo só se ele chamar); a Hellem dormindo não ouve a fita da noite 4; falas seguradas que só reagiam somem depois de 10 min; respostas diretas dela também esperam; fogo em pares de chamas fixas na face do painel; corneta com a mangueira entrando por trás do punho; mangueira de 1,3 m; a Hellem vira no lugar antes de andar e se vira para o destino ao chegar; rádio portátil ensinado uma vez por jogador; textos da fita K e do "fogo apagou"; 5 screenshots novas em inglês (dev/out/store/screenshot_*.png); STEAM.md com a proposta de texto (aguarda o Allan).
- **Decisão do Allan:** numa campanha muito fraca (Hellem foi embora sem cortar a K-49, Teo perdido) a noite 5 não tem final bom possível. Intencional ("cada noite pesa") ou dar uma saída (ex.: o robô corta as soldas)?
- **5ª rodada (17/10):** `docs/revisao/R5_visual.md` (NÃO), `R5_mecanicas.md` (NÃO) e `R5_design.md` (**SIM**: nada grave do lado do programador). Corrigido depois: a Hellem girando para sempre ao sair de "home" (trecho de caminho de comprimento zero; teste novo); fogo encostado na face da malha do painel (estava 27 cm à frente) e o jato ainda alcança (o próprio painel não conta como parede); fuligem mais forte; facho aceso ao olhar para baixo e voltar; a lanterna gira no punho para a lente olhar para onde ele olha (teste); jato do extintor em riscos alinhados ao voo; corneta da cópia de fora mirando como a de dentro; prova da Hellem só segura a noite 5 se algum evento ainda puder revelá-la; a armadilha do gerador com ela dormindo não tira confiança calada; tarefa cancelada quando ela sai da estação; "Rearmar" some com o painel em chamas; [Q] num menu não larga o extintor; o jato não enche o registro de ações; screenshots novas (debate do ENSAIO no lugar do rádio vazio).
- **6ª rodada (17/10):** `R6_mecanicas.md` **SIM** (584 testes na cópia limpa, nenhum grave), design já **SIM** na R5, `R6_visual.md` NÃO só pelo fogo. Corrigido depois: chamas refeitas no shader (ruído deformando o corpo, pontas rasgadas, brasa na base, variação por dentro), na proporção certa (esticadas viravam faixas), 7 cm à frente da face e cruzadas a ±20°, luz do fogo mais longe e mais fraca; a rajada do jato guarda o primeiro instante (replay); aviso quando uma afirmação respondível fica aberta 2 min.
- **7ª rodada (17/10):** `R7_visual.md` NÃO (o fogo de frente parecia papel; o pó subia sem tocar o fogo a 1,6 m ou menos). Corrigido depois, com o pedido do Allan ("faísca, a labareda indo pra cima, consumir o painel, bastante fumaça"): chamas de uma imagem fotográfica de fogo feita no Meshy (text-to-image, 9 créditos; `assets/textures/fx/fire_tongues.png`, shader aditivo `flame_tex.gdshader` que tremula e alterna as chamas); línguas que se soltam e sobem; faíscas de curto-circuito em rajadas, caindo e quicando no chão, com estalo; a fuligem cresce e escurece o painel enquanto queima; fumaça espessa cinza-escura que sobe e se espalha pelo teto; o pó do extintor só bate no chão (o campo de altura tomava o tampo do painel por chão).
- **Fechamento (17/10):** fogo do painel e do bonde com chama filmada (CGHEVEN, CC0); fuligem visível subindo sobre os mostradores; pó do extintor alcança o fogo de perto (sem turbulência); o vulto virou um senhor (homenagem ao pai do Allan, em pé ou sentado nas cadeiras); facho segue a lente ao subir o braço. Revisores: mecânicas e design SIM; visual com os graves corrigidos depois da R8.
- **Versões geradas** de uma cópia limpa do GitHub: `builds/windows/DeadAir.exe` e `builds/linux/DeadAir.x86_64` (1,6 GB cada; templates 4.6.2 instalados). O pacote abre sem erros.
- **PR #1** (audio-realista → main) aberto em https://github.com/amthedev/dead-air/pull/1, sem conflitos: o push direto no main precisa da aprovação do Allan.
- Médios conhecidos que ficaram: corneta do extintor parece uma bola preta em 1ª pessoa; pés da Hellem deslizam um pouco ao começar/parar de andar.

## Dificuldade (pedido do Allan, 18/10)

- **Noite perdida = jogar de novo.** Cada `mission.json` tem `failed_outcomes` (m01 `silencio`; m02 `ignorado`; m03 `incendio`, `perdidos`; m04 `fora_de_alcance`; os finais do m05 não mudaram). Perdeu: nada é gravado na campanha, o "Continuar" volta para a mesma noite e a tela final só oferece "Tentar a noite de novo", "voltar à decisão" e o menu (`Simulation.failed()`, `SaveSystem.stay_on`).
- **Sem confirmação nas cargas:** um clique liga; acima da capacidade, o disjuntor cai na hora (`load_rows.gd`).
- **Painel pega fogo mais fácil:** cada desarme esquenta 0,6 (dois em ~8 min queimam) e, depois de um desarme, manter o painel no limite da capacidade continua esquentando (fogo em menos de 2 min; painel frio no limite não esquenta, porque as noites 4 e 5 já começam em 12/12). O aviso "cheiro de queimado" vem junto com o primeiro desarme (`PanelFire.LOAD_HEAT`, sinal `hot`).
- **Manutenção** (`scripts/sim/upkeep.gd`, em segundos reais, na sala de força):
  - diesel: o gerador gasta conforme a carga (tanque cheio = 14 min no máximo); abaixo de 18% engasga (as luzes piscam); a 0 morre até alguém pôr um galão (+45%, nos tambores com a placa DIESEL);
  - filtro de ar: entope com a ventilação ligada (10 min, 4× mais rápido com o painel pegando fogo); a 0 o ventilador trava até alguém limpar (a caixa "FILTRO DE AR" na parede oeste);
  - cada serviço segura o jogador no lugar por 4–5 s; o console de energia mostra DIESEL e FILTRO.
- **Alucinações mais frequentes:** o medo sobe mais rápido (`PlayerMind`), sons a cada 5–12 s e vultos a cada 9–20 s.
- Versão do save: 6.
- **Cenas de gameplay para divulgação** (18/10): `tools/gameplay_record.sh [-v] [corte ...]` grava os cortes em primeira pessoa, sem HUD nem texto (`dev/gameplay.tscn`: cadeira, apagão, corredor, fogo, ar, eco; e, das tomadas do trailer, o olho da CAM-03, o bonde na CAM-04 e o robô), a 60 fps em 1920x1080 (`-v`: a versão vertical 1080x1920, recortada do meio do MP4 horizontal), e converte cada um para MP4 em `~/Downloads/DEAD_AIR_gameplay`, apagando o AVI na hora.
- **O vulto do velho** não olha mais para os lados (pedido do Allan, 18/10): em pé ele usa dois movimentos do Meshy feitos para ele (text-to-motion), "Stare" (parado, respirando, olhando fixo) e, de perto, "Tilt" (a cabeça inclina devagar para o lado e fica). As animações foram extraídas para `assets/models/characters/elder_anims/` por `dev/extract_elder_anims.gd`.

## Desempenho (19/10, medido no M4, estação, quatro vistas)

- **Mac com tela Retina:** o 3D passa a ser desenhado a 0,65 da resolução e reconstruído pelo MetalFX (`Settings.retina_mac`), só quando o jogador ainda não mexeu na escala. Antes era a resolução cheia (5,4 milhões de pixels por quadro). Visual comparado lado a lado: igual, com o texto do rádio legível.
- **Peças pequenas sem sombra própria** (`Station._small_casters_off`, menos de 35 cm de diagonal): pastas, papéis e caixinhas eram redesenhados dentro do mapa de sombra de cada lâmpada. Ficam de fora: luminárias (a sombra delas desenha a luz na parede), personagens, robô e o que se carrega.
- **Alto:** rádio 22,9 → 38,9 fps; corredor 21,4 → 35,3; sala de força 26,9 → 44,0; câmeras 28,3 → 47,3. **Baixo:** 39,5–48,9 → 47,0–52,8.
- Testado e descartado: sombra em paraboloide duplo (vaza luz no teto e na parede do corredor) e corte de sombra por distância (sem ganho: a estação é pequena).
## Vozes do servidor (19/10)

- **Operador / ENSAIO com a voz do Lucas Gabriel:** as 64 tomadas dele no site (61 falas do ENSAIO e as 3 transcrições das fitas) substituíram as geradas por IA. Ficam por IA só `m05.ensaio.silent` e `tapes.lab_master_transcript`, que ninguém gravou.
- **Hellem:** já estava com as 179 tomadas da atriz (importadas na madrugada de 19/10); nenhuma foi regravada depois.
- `ADMIN_KEY=... python3 tools/import_server_voices.py` baixa as tomadas pela API de admin, trata (grave, chiado, presença, de-esser, compressor, silêncio das pontas, -19 LUFS) e grava em `assets/audio/voice/pt_BR/`. Precisa do `oggenc` (`brew install vorbis-tools`).
- `data/voice_bundle.json` diz qual tomada do servidor cada voz embutida é: o VoiceSync não baixa de novo, crua, uma tomada que o jogo já traz tratada (e apaga a cópia crua baixada antes). Escolher outra tomada no painel continua chegando ao jogo sem atualização.

## Próxima tarefa

1. **O Allan jogar a campanha inteira em ordem** (1 → 5), pelo menu. O capítulo 5 cita as escolhas reais das noites anteriores, e o final oculto exige as cinco peças guardadas. No capítulo 3: dá para entender que a CAM-04 pula entre duas versões? Montar a linha do tempo foi gostoso ou confuso?
2. **Fase 5 (lançamento), a parte do Allan** (lista completa em `docs/STEAM.md` §2):
   - conta Steamworks e o app (US$ 100);
   - mandar o **App ID**, que eu coloco no jogo;
   - criar as 14 conquistas;
   - ligar o Steam Cloud (Auto-Cloud);
   - subir os depots;
   - responder o questionário de IA e o de classificação;
   - publicar.
3. **Fase 5, o que falta:**
   - o Allan aprovar o PR #1 (vai para o main);
   - testar `builds/windows` no PC do amigo (RTX 2050);
   - depois de ter o App ID, gerar as versões com ele (os templates já estão instalados).

## Como rodar

```bash
$GODOT --path .                                   # menu principal → Capítulo 1 ou 2
$GODOT --path . res://scenes/station/station.tscn  # direto na estação (capítulo 1)
$GODOT --path . res://scenes/station/station.tscn -- --mission=m02   # direto no capítulo 2
$GODOT --path . res://scenes/station/station.tscn -- --mission=m03   # direto no capítulo 3
tools/run_tests.sh -gdir=res://tests -ginclude_subdirs -gexit        # 130 testes GUT, headless (~2 min)
```

**Argumentos de desenvolvimento da estação** (depois de `--`):

| Argumento | O que faz |
|---|---|
| `--view=x,y,z,yaw,pitch` | Posiciona a câmera do jogador |
| `--advance=<s>` | Avança o relógio da missão |
| `--focus=<console>` | Entra em foco num console |
| `--zoom=<0-2>` | Aproxima uma câmera do banco de câmeras |
| `--intents=<json>;<json>` | Aplica intenções na simulação |
| `--analyze=<fato>` | Aperta ANALISAR na nota desse conflito no quadro de sinais (ex.: `cam03.alimentacao`, depois de `--intents` achar os cartões) |
| `--perf=1` | Mede desempenho |
| `--lights=off` | Desliga as luzes |
| `--quality=high\|medium\|low` | Preset gráfico |
| `--probe=taa+triplanar+decals+lampshadows+fog+ssao` | Desliga recursos, para medir o custo de cada um |
| `--mission=m02` / `m03` | Começa direto nesse capítulo |
| `--robot=x,z,yaw[,luz[,y]]` | Põe o robô num ponto do túnel, em coordenadas do túnel (ex.: Sala K: `-8.6,-12,90,0`); o elevador já fica embaixo. A galeria K e o laboratório ficam em `y = -3` |
| `--cam=x,y,z,tx,ty,tz[,fov]` | Câmera fixa olhando para um ponto (o mouse do Allan não mexe nela); o 7º valor é o campo de visão (ex.: `9` para um close no rosto). Dentro do túnel some `(8.4, -4, 7.8)` às coordenadas do túnel |
| `--torch=on` | Acende a lanterna do jogador (capturas com a luz cortada) |
| `--flag=a,b` | Liga flags do mundo como se a história tivesse chegado lá (ex.: `hellem.scar`, `k.antenna`, `k.cut.lab`) |
| `--press=move_forward,move_left` | Segura ações de entrada (dirigir o robô numa captura) |
| `--click=x,y` | Clica nesse ponto da tela a cada 0,35 s (mão tocando a tela) |
| `--tune=0.05` | Gira a sintonia do rádio a cada 0,4 s |
| `--armsdebug` | Pontos vermelhos nas pegadas pedidas pelo console e verdes nos alvos dos pulsos |
| `--cam03door=<s>` | Segura a porta do elevador da CAM-03 aberta |
| `--hellem=sit:<clipe>` / `stand:<clipe>` / `fall` | Prende a Hellem numa pose (cap. 2), para captura |
| `--hellemat=k49` | A Hellem já parada num dos pontos dela (`k49`, `cameras`, `panel`, `archive`...) |
| `--trust=80` | Confiança da Hellem (a descida do poço no cap. 5 pede 70) |
| `--epilogue=silencio_real\|no_ar\|operador\|antes` | Encerra a noite ali e joga o final do cap. 5 (não salva nada) |
| `--probe=grain+taa_on+nofxaa+sharpen_half+...` | Liga/desliga efeitos para medir ruído (ver `dev/noise_audit`) |

Os nomes de console são: `radio`, `cameras`, `board`, `sensors`, `map`, `power`, `tapes`, `robot`, `works_log`, `shift_notes`; no capítulo 2 também `recorder` e `plan` (e não há `works_log`).

**Ver um cenário da cidade com câmera livre:** `$GODOT --path . res://dev/capture.tscn -- --scene=res://dev/set_view.tscn --set=metro --cam=x,y,z --at=x,y,z [--open] --out=dev/out/x.png` (`--open` abre o elevador da Linha Norte)

**Ver a Sala K com câmera livre:** `$GODOT --path . res://dev/capture.tscn -- --scene=res://dev/tunnel_view.tscn --cam=x,y,z --at=x,y,z --out=dev/out/x.png`

**Trailer** (Movie Maker, 1080p a 30 fps, no máximo 2 janelas por vez): `tools/trailer_record.sh [-j 2] [tomada ...]` grava as tomadas em `dev/out/trailer2/` (sem argumento, grava todas: menu, corredor, rádio, anomalia, quadro da rede, Hellem bebendo, robô com farol e visão noturna, CAM-04, linha do tempo, porta K-49, cicatriz, laboratório, CAM-03, No Ar, Eco). Depois, `tools/trailer_assemble.sh` corta, põe as cartelas (`dev/title_card.tscn --line= --sub=`), o zumbido de fundo e o chiado de rádio, e grava `~/Downloads/DEAD_AIR_trailer.mp4`. As tomadas dos capítulos 3 a 5 usam os próprios argumentos de dev da estação (veja o script).

**Captura:**

```bash
$GODOT --path . res://dev/capture.tscn -- --scene=res://scenes/station/station.tscn --out=dev/out/x.png --view=...
```

**Medir o modelo** (vista ortográfica frontal com grade de 10 cm):

```bash
$GODOT --path . res://dev/capture.tscn -- --model=<glb> --front
```

## Feito

### 16/10/2026 — Trailer de gameplay de 60 s (pedido do Allan)

- `~/Downloads/DEAD_AIR_trailer_gameplay_60s.mp4` (57,5 s, 1080p, 30 fps, -16 LUFS) e `~/Downloads/DEAD_AIR_gameplay.mp4` (40 s só de gameplay, com a interface na tela).
- Gameplay em primeira pessoa: andar até as câmeras e aproximar a CAM-02; ligar a bomba e derrubar o disjuntor, a estação apagar, lanterna e rearmar a alavanca; corredor no escuro; dirigir o robô (farol → visão noturna) e girar a válvula V-3. Entre elas, as tomadas de história (CAM-03, quadro, CAM-04 em chamas, Hellem, porta K-49, cicatriz, amplificador, Eco) e 5 cartelas.
- Só os sons do jogo, sem vozes nem legendas de fala (o barramento Voice fica mudo e as falas gravadas do rádio não tocam).
- **Gravado acelerado:** tudo roda a 2× (`Engine.time_scale` e `AudioServer.playback_speed_scale`), o que dá metade dos quadros. `tools/trailer_speed.sh` desacelera: refaz os quadros do meio por interpolação de movimento e volta o som ao tom certo. O áudio é gravado a 96 kHz por um `override.cfg` temporário, apagado depois; sem ele, os agudos acima de 12 kHz se perdem. Movimentos rápidos de câmera (o "encostar" na tela de um console) borram na interpolação, por isso a edição só usa os trechos calmos.
- **Ferramentas:**
  - `dev/trailer_play.gd` joga um roteiro de `dev/trailer_plans/<tomada>.txt` com as ações do `human_play`, mais `do <expressão>` para preparar o estado;
  - `tools/trailer3_record.sh [tomadas]` grava tudo, 2 janelas por vez;
  - `tools/trailer3_cards.sh` gera as cartelas;
  - `tools/trailer3_assemble.sh` desacelera, monta e grava os dois vídeos (a edição fica em `tools/trailer3_cut.sh`).
  - Em `dev/trailer.gd`: novas opções `--speed=` e `--mute-voices`; os avisos do sistema não aparecem mais nas tomadas de cinema.

### 16/10/2026 — Extintor com bico na outra mão e corte da K-49 passo a passo (pedido do Allan)

- **Extintor** (`scripts/station/extinguisher.gd`): o corpo fica baixo à direita, **sem a base** (a base fica no chão) e **sem a mangueira presa ao corpo** (as duas saem da malha na hora de pegar); a mangueira agora é uma corda (verlet, 16 pontos, 0,31 m) presa na saída da válvula e na traseira do bico, que balança e pende com a câmera; o **bico** (corneta de plástico + virola de aço + pedaço de mangueira) é um modelo do Meshy (`extinguisher_nozzle.glb`, text-to-image 9 + image-to-3d `hero` 35 créditos), seguro "na mão esquerda", **sem mãos na tela**, apontado para onde a mira olha (3 m). O pó sai da boca do bico: um jato fino e rápido que desacelera e se abre, sobre uma névoa lenta que se espalha (duas emissões, textura de nuvem com ruído no lugar do disco liso). O bico treme enquanto sai pó. Soltar com [Q] devolve o corpo à base. Testes: `tests/unit/test_extinguisher_hose.gd` (4).
- **Maçarico da Hellem na K-49:** clipe novo do Meshy (`pose-he-weld-steady`, text-to-motion prime 10 + animations 3 = 13 créditos, no rig v2), `hellem_weld_steady.res`, `MaraActor.WELD = "z/weld_steady"`: ela ajoelha **colada na porta** (`CLIP_OFFSET` 0,43 m, medido na média do bico) e segura o maçarico firme; antes balançava ±4 cm para os lados e para cima e para baixo. O corte anda sozinho: `MaraActor.torch_aim` inclina o maçarico no punho (até 15°, ~1 cm/s) em volta da linha horizontal que cruza o alcance dele, para o bico subir e descer na barra sem se afastar; a estação manda o bico para **a primeira fileira ainda inteira, de cima para baixo** (`WeldBar.next_row_y`). `WeldBar`: a barra desceu para y 0,52–0,59 (a altura do bico do clipe novo); o calor vai quase todo para a fileira de cima (e um pouquinho para a seguinte), pela distância do bico à coluna e à altura (`SEL`, `Y_NEAR/Y_REACH`); `RATE` 0,18, `COND` 0,03. Medido: acende aos 52 s, primeira fileira cortada ~8 s depois, uma a cada 2,5–5 s, tudo cortado ~31 s depois (a tarefa dura 90 s reais), sem o clank da sobra. Teste novo `test_cut_crawls_down_the_kerf_row_by_row`.
- **Verificado por mim, sem o agente inspetor** (o Allan pediu para não usar agentes em paralelo): capturas do bico e do pó de frente e de lado, do corte inteiro em plano aberto e de perto (a fenda abre de cima para baixo, o bico acompanha), do ajoelhar. Suíte: 555/555.
- **Falta / para olhar jogando:** o pó não colide com nada (atravessa parede); o ajoelhar da Hellem escorrega 43 cm de lado durante a transição de 0,9 s (é o `CLIP_OFFSET`; sem pé fixo, o `FeetOnFloor` não está nessa pose); a inclinação do maçarico é a única coisa feita por código na pose (um giro de punho), o resto é o clipe; o extintor de verdade ainda precisa ser visto com o fogo do painel.
- **Atenção:** `extinguisher.gd`, `panel_fire*.gd` e o resto do fogo do painel eram de outra sessão, ainda sem commit; reescrevi o `extinguisher.gd` por cima (a API de fora é a mesma: `player`, `fire_at`, `carried`, `reaches_fire`). O commit leva só o meu pedaço.

### 15/10/2026 — Porta blindada: o batente fica na parede, só a folha gira (pedido do Allan)

- **Defeito:** a porta abria com o "portal" inteiro (a moldura grossa do modelo) girando, num pino chutado, e os ferrolhos ficavam parados. O modelo do Meshy é um casco único (moldura em relevo + folha); nada estava separado.
- **Meshy:** novo Auto Split `by_parts` (`01a140d4`, 10 créditos, conta 2 com `--force`, o Allan aprovou) em 12 peças: 4 ferrolhos, volante, 3 dobradiças (tira + cilindro), a trinca de trás, 3 camadas grandes (placas e moldura). Saldo: conta 2 com 3 créditos; conta 1 intacta.
- **`dev/articulate`:** modo `rrect(...)` no `keep` (a folha é cortada da moldura por um contorno limpo, não pelo corte irregular do Meshy), `tubes` (a borda da folha e o vão da moldura: o casco é oco e a folha cortada ficava só em duas chapas), `bands` (anel preto de borracha por cima da linha do corte, esconde os dentes) e `body_two_sided`. Spec em `data/articulation.json` (`blast_door.glb`): pivôs `leaf` (dobradiças, no eixo real dos cilindros), `plate` (folha), `wheel` e `bolt_0..3` (deslizam).
- **`MaraArrival`:** só a junta `leaf` gira (−103°, 6 cm da parede norte); o volante puxa os 4 ferrolhos (0,19 m) antes de a folha andar, e eles voltam a avançar ao fechar; o jogador na varredura é empurrado a 2,2 m/s para o lado em que está (sem colisão durante o giro: a depenetração antiga o jogava 0,6 m em 3 quadros e o deixava atrás da folha); `LeafBody` na folha. A caixa de papelão saiu da varredura (x 10,9 → 9,9). Vão da parede preenchido ao lado livre e em cima (luz passava ao lado da moldura vista do vestíbulo). A porta ganhou `qa_embed_ok`.
- **Inspetor, 2 rodadas:** 6 defeitos na 1ª (jogador atravessado, serrilhado na dobradiça e na borda, ferrolhos soltos, fresta no vestíbulo, eixo 1 cm fora); dobradiça, ferrolhos recuados, eixo, folga da parede e tempo ficaram bons na 2ª. Mudanças depois dela (anéis de borracha, assento dos ferrolhos, empurrão gradual, preenchimento do vão) foram só capturadas por mim, **sem 3ª rodada do inspetor**. Resta serrilhado fraco da borda traseira da folha aberta, visível só a ~1 m.
- **Testes:** 536/536; `qa_world` da estação sem problemas.

### 15/10/2026 — Estação: mundo persistente e máquinas com peso (sessão principal)

- **Trancas do mundo persistente** (09fdc27): arquivo de aço, mural, gravador, amplificador, porta K-49, cabo K e riser existem em todas as noites. O que ainda não é da noite fica trancado, coberto ou lacrado, com frase e som. Depois de aberto continua aberto, inclusive ao salvar e carregar (`data/locks.json`).
  - O arquivo trancado dá dois trancos contra o ferrolho, com chocalho.
  - A gaveta forçada e a estante esperam a mão da Hellem (ou ela parada perto). Se ninguém vier, só terminam fora da vista.
  - Lona e cortiça soam como batida grave.
- **Máquinas com peso** (f404052):
  - `Console.drive_joint` agora usa `Motion.Drive`, sem lerp.
  - Alavanca das câmeras: a vista só se inclina depois de 70% do curso, com clique.
  - Teste de lâmpadas e lâmpadas piloto com aquecimento de filamento.
  - Chaves da sala de força com dois quiques.
  - Bobinas do deck: partem 0,4 s depois do "thunk" e ganharam raio variável. O modo pátio, que ficava parado e mudo, foi corrigido.
  - Canetas dos sensores em mola, sem `randf` por quadro.
  - Luminárias como pêndulos que vêm da fonte do tranco e dormem.
  - Gerador: sobe em ~4,5 s e desce em ~7,5 s, passando pela ressonância.
  - CCTV: porta do elevador em tempo real, bolsa caindo e vão da ponte com queda e oscilação amortecida.
- **Pendente para a outra sessão (Hellem/mãos):**
  - Falta o sinal `MaraActor.touched("drawer"|"shelf2")`.
  - Os lugares `SPOTS.cabinet` e `SPOTS.archive` ficam no caminho da gaveta e da estante: recuar ~20 cm.
  - O `blast_door.scn` sem commit bate na parede em `test_world_qa`.

### 15/10/2026 — Pontos cegos, 2ª rodada (sessão Pontos cegos + agentes)

- **Testes apagavam o save do Allan** (crítico; 7b46394): toda rodada de testes usava o `user://` real, apagava os saves e reescrevia `campaign.json` com resultados de teste. Agora testes, ferramentas headless, capturas com argumentos e Movie Maker usam `user://_dev/<pid>/`, apagado no fim (`scripts/autoload/user_dir.gd`). Os saves antigos do Allan não voltam.
- **Dublagem:** roteiro por personagem em `docs/DUBLAGEM.md` + `docs/dublagem/*.csv` (4 vozes, ~220 falas). O jogo já toca `assets/audio/voice/<locale>/<chave>.ogg|wav|mp3` (e117b2d): a fala começa com a legenda, a legenda espera a gravação, rádio sem energia corta, fitas digitam no ritmo da voz; fala sem arquivo mantém o chiado. Volume das vozes nos ajustes.
- **Música do menu entrando na noite:** o zumbido saiu do menu (d025ac3).
- **Noites jogadas pela tela como pessoa** (`docs/PLAYTEST_03.md`): noite 2 (Linha K isolada, 9/9) e noite 3 (viaduto e incêndio), com as correções de objetivo, rádio, deck, teclas do robô e falas do Teo. A noite 4 está em andamento.
- **Noite 1 mais clara** (9d9a743): "1 fonte independente" explicado, a Hellem diz o plano, o mapa convence, "confie em mim" pede confiança 60, aviso do portão só depois de ler o cartão, a sintonia importa (fora de 147,30 a fala chega em pedaços e é repetida na volta; a legenda diz onde sintonizar).
- **Som × causa** (11dec8a, 13b1b14): elevador do robô sem loops empilhados, passos no contato do pé, relés e disjuntor no batente da alavanca, luzes mudando quando a alavanca pousa, rangido seguindo a folha das portas, porta blindada nas dobradiças certas, volante voltando ao fechar.
- **Acabamento:** cadeira do rádio com colisão, faixas da sala de energia, área do registrador, objetivo compacto no canto direito dentro dos consoles, notas sem linha vazia e fora das telas, halo da névoa some com a lâmpada, tubo da oficina sem piscar à toa, telemetria do robô legível, ajustes alinhados, vidro das lâmpadas apaga com a luz.
- **Sala K na noite 2:** HUD "BASE 12 m", fala da Hellem dizendo onde é o duto. O cabo K na parede do túnel fica com a sessão do robô.
- **Windows:** `~/Downloads/DEAD_AIR_teste_windows_14-10.zip` gerado do `main` (9921fc0), testes verdes numa cópia limpa. `main` = `audio-realista` até 9921fc0.
- **Em andamento (agentes):** porta K-49 (soldas que caem, sem atravessar a estante), corrente visível na CAM-02, achados menores da noite 3 e escala do HUD em 1080p, noite 4 pela tela.
- **Decisões pendentes do Allan:** noite 3 — atrasar o arco da SE-07 (`hazard.at` 0,5 → 0,8) e relatório do fim dizendo a hora do desarme; a tela do rádio no Eco ganhar "SEM SINAL"/chuvisco; apagar o zip de 13/10 em Downloads.
- **Aberto:** prancheta pega pela mão (tentativa reprovada pelo inspetor); HUD não escala em 1080p (agente trabalhando); mão do operador chega à alavanca depois de ela virar (sessão das mãos).

### 14/10/2026 — Som realista: síntese física no AudioDirector + créditos do Allan (pedido do Allan) — branch `audio-realista`, sem push

Pedido: "som em tudo que faz som, realista"; e nos créditos da tela inicial, o nome do Allan em tudo, sem citar IA.
- **Síntese física** (`scripts/autoload/audio_director.gd`, commit 66903c6): reescrevi os 19 sons sintéticos para soar como equipamento analógico de verdade (registro Iron Lung / Alien: Isolation). Decisão com o Allan: sem baixar da web (Freesound pedia login que não completou; fontes CC0 sem-login eram "som de jogo" ou de licença arriscada). **relé** (o mais usado): armadura + repique + mola, com corpo metálico (`_metal_hit`); **disjuntor**: clack + estalo + thud do gabinete; **zumbido**: 50/100/200 Hz de transformador, sem hiss; **ventilação**: blade-pass; **motor**: rotação + comutação; **maçarico**: turbulência + sibilo; passo/cadeira/pingo/batida com física de impacto. Taxa 22050→44100. `_seamless` novo (fold-and-trim) → loops sem clique.
- **Integração** (commit b0f7ef1): juntei as melhorias de disparo de outra sessão (anti-retrigger `_may_start` 30 ms + `MAX_VOICES` 6; recusa loop como one-shot) e o som **scrape** (escotilha de aço, usado em `mara_arrival.gd`). As funções de loop (`loop_3d`/`set_loop`/`stop_all_loops`) foram restauradas depois que um agente de outra sessão as removeu (quebrava o jogo). **Dono do `audio_director.gd` agora é a sessão de áudio**, por acordo entre sessões, para não haver edição concorrente. Preservados dela: voz gravada (VoiceLines, bus Voice) e drone silenciado no menu / -20 dB na estação.
- **Créditos** (commit 60e29e0): a tela de Créditos mostra "Um jogo de Allan Matheus." e a seção **Autoria** com o nome dele e os papéis (design, programação, modelagem 3D, arte 2D, som e música). Saíram Meshy e Claude (modelos do Meshy são do Allan pelo plano Pro). Ficam, porque a licença obriga: Godot (MIT), fontes (OFL), GodotSteam/Dialogue Manager (MIT), aviso da Valve. `tools/build_credits.py` não regenera as linhas de IA.
- **Verificado:** a estação sobe limpa; análise espectral dos 19 sons (zumbido domina 100 Hz, nada clipa ≤0,98, loops sem clique na junção, relé com 2 eventos, eco com sweep descendente) — retrato onda+espectrograma olhado um a um; ataque dos impactos <2 ms (batem no quadro visual); créditos renderizados headless em PT e EN sem nenhuma IA citada. **Inspetor de acabamento** aprovou maçarico (click→chama+pop+rugido, faísca só em contato) e disjuntor (som no batente da peça, lâmpadas/agulhas no mesmo quadro) sem defeito de timing.
- **Testes:** 390/395. As 5 falhas são de `test_motion.gd`/`test_station_m04.gd` (sistema de movimento do robô de outra sessão, arquivos ainda não rastreados) — não são do áudio.
- **Aberto:** veneziana/tampa/volante do robô (`tunnel_set.gd`) ainda mudos — delegado à sessão dona do arquivo (o director já tem motor/scrape/relay prontos). `git push` da branch quando o Allan pedir.

### 14/10/2026 — Primeiro playtest humano e partida "como pessoa" (sessão Pontos cegos)

- **Relatório completo:** `docs/PLAYTEST_02.md`. Junta os registros reais do Allan (noites 1 e 2) e a noite 1 jogada pelo `dev/human_play.gd`, com teclado e mouse simulados e cada quadro gravado.
- **Corrigido:**
  - **Continuar uma noite salva montava a estação da noite 1** (crítico; 721f63a).
  - **O registrador da noite 2 exigia 30 s parado, sem aviso.** Era o motivo de o Allan ter travado. Agora o K2 vem do salto da pena 3, com indicação na tela, e o objetivo marca os passos.
  - **Menus do rádio:** a marca "já tentou" diz a verdade e as listas não mudam de lugar.
  - **Interface:** os avisos não cobrem o objetivo; a anomalia da CAM-03 dura 10 s com aviso; o fim da noite foi acelerado.
  - **Noite 2:** acabou o spam de sinais; o disjuntor bloqueado avisa e o ANALISAR responde.
  - **Relatório do fim:** não acusa mais quem acertou.
  - **Visual e outros:** mesa do mapa; prancheta das anotações; quadro cinza entre o menu e a estação; menu em 720 px; fone novo realista na bancada; piso de preto (a tela nunca fica 100% preta).
  - **Decisões do Allan:** esperas em tempo real; o Teo sai sozinho com plano novo depois das 03:30.
- **Ferramentas:**
  - `dev/human_play.gd`: jogar como pessoa, numa cópia APFS com pasta de dados própria.
  - `tools/playtest_report.py` lê os registros de playtest.
  - Os cliques do `human_play` falham quando a janela perde o foco para janelas de outras sessões. O jogo em si responde: o ANALISAR foi conferido pelo caminho 3D.
- **Aberto:**
  - **Cadeira do rádio sem colisão e prancheta sem mão ao levantar.** O agente parou no limite de uso; a lista está em `docs/PLAYTEST_02.md`.
  - **Itens menores ainda abertos** em `docs/PLAYTEST_02.md`.
  - **A noite 2 inteira ainda não foi jogada do começo ao fim** depois das correções.

### 14/10/2026 — Som mais realista (pedido do Allan: "som em tudo, realista") — branch `audio-realista`, sem push

Reescrevi o banco de sons sintéticos do `AudioDirector` (`scripts/autoload/audio_director.gd`) para soar como equipamento analógico de verdade, no registro Iron Lung / Alien: Isolation. Decisão (com o Allan): sem baixar da web — o Freesound exigia login que não completou, e as fontes CC0 sem-login eram ou "som de jogo" (Kenney) ou de licença arriscada para um jogo comercial (Internet Archive). A síntese local não gasta crédito do Meshy e dá controle total.
- **relé** (o mais usado, 12×): armadura batendo + repique de contato + mola soltando, com corpo metálico ressonante (`_metal_hit`); **disjuntor**: clack + estalo da mola + thud grave do gabinete; **zumbido**: 50/100/200 Hz de transformador (magnetostrição), sem o hiss; **ventilação**: rush de ar + batida de pá; **motor**: rotação + comutação; **maçarico**: turbulência + sibilo; **passo/cadeira/pingo/batida** refeitos com física de impacto.
- Taxa 22050→44100 (metais mais limpos). `_seamless` reescrito (fold-and-trim equal-power) → loops sem clique na emenda.
- A substituição por arquivo continua valendo: `assets/audio/sfx/<nome>.ogg` tem prioridade sobre o som sintético.
- **Verificado:** análise espectral (zumbido domina 100 Hz, nada clipa ≤0,98, loops sem clique na junção), a estação sobe limpa e o import headless do projeto não acusa erro. A tela de ajustes já tem volume de Radio/Ambience/SFX. Ferramenta nova: `dev/audio_dump.tscn` exporta os 19 streams para WAV.
- **Sincronia som×causa (15/10, `dev/audio_sync.tscn`, CSV por quadro + Movie Maker):** o elevador tocava um loop como som avulso a cada 0,45 s (cada cópia ficava para sempre) → um guincho só, pela velocidade da plataforma; porta blindada e K-49 rangiam antes de a folha andar → rangido no início do giro, clank quando os ferrolhos/soldas cedem, catraca no volante, fechamento batendo com velocidade; passos tirados do próprio pé (`FootSteps`, no contato do calcanhar, operador e Hellem, −8 dB porque o tom da sala os enterrava); alavancas e disjuntor do painel soam ao chegar no batente; zumbido do gerador e bobinas da fita sobem e descem com o motor; esteiras do robô com som; ronco do maçarico sobe com a chama. Ataque medido no áudio gravado: +7 a +47 ms do quadro da causa.
- **15/10, disjuntor e portas (vídeo+áudio do Movie Maker olhados quadro a quadro, inspetor):** luzes, relé (agora 3D, no painel), tranco e aviso do disjuntor só quando a alavanca chega ao batente; a Simulation continua instantânea e só a apresentação espera (`PowerConsole.fed`/`breaker_shown`/`breaker_landed`; telas, lâmpadas e texto da tela de energia também). Alavanca e interruptores vão até o batente real (mola que acelera e para seca com um ricochete; o rearme é empurrado até o centro da mola e estala no batente), e o som sai no quadro em que chegam (o lerp antigo partia na velocidade máxima e nunca chegava). Rangido das portas segue a velocidade da folha o giro inteiro (`HingeCreak`: loop `creak_loop` se existir, senão one-shots encadeados). Blindada: girava pelo lado da tranca (as dobradiças voavam com a folha) → gira nas dobradiças, abre para o corredor encostando a 5 cm da parede, folha com colisão; volante dá um tranco ao soltar e volta duas voltas com catraca ao fechar; batida no passo do contato, rangido cortado nela, tranco leve. K-49: folha sai com aceleração, aviso junto da folha. As luzes mudam na própria chamada em que a alavanca pousa (`_update_lights` no sinal). Medido: efeito no quadro da causa; o áudio do Movie Maker chega 1 quadro depois em todas as ações.
- **Falta:** ouvir no jogo rodando; alavanca e interruptores do painel não esperam a mão do operador (`Console.part_free`, da sessão das mãos); K-49 (15/10, cebbd1d): uma barra soldada sobre a fresta, cortada célula a célula onde a chama bate (brilho, escória que cai e esfria na soleira), cordões pintados tirados da textura, folha gira na face (135°, com colisão), estante no canto SO, a Hellem puxa a folha pela alavanca e ela segue por inércia; falta (inspetor, 3ª rodada): a mão não fecha bem na alavanca e o puxão é só o braço (pede um clipe de puxar com passo atrás), ela espera a 1,3 m das dobradiças e a folha passa rente à mochila, o canto de trás da folha entra no batente nos primeiros ~20° e a borda do poste fica serrilhada (malha "tampão" de 37 cm: refazer no `dev/articulate`); operador salta de pose ao parar a corrida (`player_body.gd`); o retrigger do `AudioDirector` passou a contar quadros (973e979).

### 14/10/2026 — Noite 2 destravada: o registrador diz o que espera e o objetivo marca os passos (PLAYTEST_02, "Por que a noite 2 parou")

- **K2 vem ao ver o salto da 3ª pena**, não depois de 30 s reais olhando em silêncio. Em foco no registrador ligado (depois de a câmera parar), com a carga fantasma no papel, o salto visto por meio segundo registra o K2; os saltos vêm a cada 20 s reais. Se o salto demorar, 12 s reais lendo o papel (somados entre visitas) bastam, mas só depois que um salto inteiro já está desenhado nele. Os cinco olhares do Allan (15, 17, 9, 6 e 5 s) dariam o K2 no primeiro. A regra fica em `scripts/sim/recorder_watch.gd` (`RecorderWatch`), testável sem tela.
- **O papel diz o que espera:**
  - a 3ª faixa pergunta "PENA 3: ???";
  - em foco: "OBSERVANDO A PENA 3", um cursor piscando, 8 quadradinhos que enchem até o momento do registro e "PRÓXIMO SALTO EM N s" ("SALTO!" durante o salto);
  - as pontas das penas ficam 24 px para dentro do papel; a da 3ª sobe com mola a cada salto (+4 U) e o gabinete dá um clique;
  - ao registrar: "SALTO REGISTRADO" (ou "TRAÇO REGISTRADO", pela leitura do papel), a faixa vira "K · SEM RÓTULO · SALTA A CADA 40 s" e sai o "NOVO SINAL" de sempre;
  - os textos têm fundo escuro (nenhum traço passa por cima) e somem 0,15 s antes de trocar (sem fantasma do texto antigo); tamanhos 22/24 px.
  - Os picos da 3ª pena agora saem do nível em que ela estava (antes, o primeiro flutuava 9 px acima da linha por 40 minutos).
- **O K8 saiu do registrador:** ele afirma que a CAM-03 segue no ar com o B aberto, e o registrador não mostra câmera nenhuma. Com o B aberto, o papel só diz "B ABERTO · PENA 3 SEGUE · VEJA A CAM-03". O K8 pelas câmeras não exige mais o registrador ligado: desligá-lo para aliviar a carga travava o experimento sem aviso.
- **Objetivo com passos marcados** (`"steps"` nas regras de `data/hints/*.json`, cada passo com `"done"`): "Para onde vai a energia a mais?" (registrador, planta, ANALISE), "Teste a dois" (B segurado, CAM-03) e "Siga a linha K" (etiqueta, estantes, túnel). As caixas são `[ ]`/`[✓]`, da própria IBM Plex Sans (☐/☑ não existem nela e vinham da fonte do sistema). Uma lista concluída fica 3 s com tudo marcado antes da próxima.
- Testes novos: `tests/scenarios/test_m02_recorder_watch.gd` e `tests/integration/test_station_recorder.gd`.
- **Fica para quem cuida dos avisos:** o blip do "NOVO SINAL" toca na descoberta, não quando o aviso entra na tela, se houver avisos na fila (`station.gd`).

### 14/10/2026 — Interface em 1280×720 e ritmo da noite 1 (PLAYTEST_02, itens 9, 10, 17, 18 e 21)

- **Avisos do alto sobre o objetivo (17):** o objetivo do canto ocupa uma faixa fixa (620 px, `ObjectiveHint.WIDTH`) e entra no grupo `Subtitles.TOP_GROUP`. Um aviso do centro ("NOVO SINAL", "CONFLITO") tem a largura do próprio texto e, se cair nas mesmas colunas do objetivo, desce para baixo dele. Num monitor largo, um aviso curto continua no alto. Teste de 1280×720 a 4K (`test_station_help`).
- **Objetivo sobre a folha (18):** ele se esconde enquanto a noite está pausada sob uma página (documento, pausa, cartela do fim), já no primeiro quadro dela. Os avisos e as legendas também: somem, e o tempo deles para até a página fechar. O "Jogo salvo." da pausa aparece na própria pausa.
- **Acabamento dos avisos (inspetor, 14/10):** um aviso se posiciona depois do objetivo no mesmo quadro; enquanto é lido, só desce, nunca sobe; e tem uma faixa preta a 0,45 por trás (com "fundo da legenda" ligado), para ser lido sobre telas claras.
- **Primeiro início (21):** a pergunta do objetivo já vem com "Mostrar" selecionado.
- **CAM-03 (9):** `mission.json` ganhou `"live_when"` (no cap. 1, `{"flag": "cam03.anomaly"}`): enquanto vale, o relógio não acelera de jeito nenhum (caminhada, espera, salto para o Eco). Os 20 s de jogo duram ~10 s reais. Quando a anomalia começa com a CAM-03 ligada, a imagem dela rasga e já mostra a anomalia no mesmo quadro; então o relé atrás do tubo estala e aparece o aviso "CAM-03: SINAL IRREGULAR". O alerta do LOG R5 no quadro continua igual.
- **Depois do Eco (10):** todos os capítulos têm o objetivo "O Eco começou. A noite acaba em instantes." (no 5: "Mantenha o que você escolheu até ele passar."). Depois de 12 s reais de Eco (`Sim.ECO_GRACE`), o fim da noite corre a 12× em qualquer lugar, não só num console. O cap. 5 (`resolve_at_end`) não acelera, porque os minutos finais ainda contam.
- **`dev/capture.tscn`** sai da tela cheia antes de capturar (com `video/fullscreen` ligado, o `--size` era ignorado).

### 13/10/2026 — Defeitos do primeiro playtest humano (Allan, noite 2, 35 min)

Lidos no registro `user://playtests/2026-10-13_17-33-12_m02.json` (`tools/playtest_report.py`):
- **3.000 intenções recusadas no save:** o registrador de carga pedia os sinais S03/S04 do capítulo 1 a cada quadro em que era olhado (e o quadro da rede pedia S14, a mesa do mapa S05). Causa: `Simulation.is_available()` dizia "sim" para um sinal que o capítulo não define. Agora um sinal de outro capítulo nunca está disponível, e quem pedia sem conferir confere.
- **REARMAR sem resposta:** quatro toques em quatro segundos com o disjuntor bloqueado (a armadilha do gerador trava por 5 min). A contagem existia, mas no capítulo 2 ficava escondida atrás do botão, e o aviso mandava "desligar algo". Agora:
  - o botão diz `BLOQUEADO — 4:56` contando, apagado, ou `CARGA 13/12 U`; só acende (verde, pulsando) quando o rearme funciona;
  - a linha diz `DESARMADO · RELÉS ESFRIANDO` (ou `DESLIGUE ALGO`, se a carga também passou);
  - o toque recusado avisa por quanto tempo; o desarme sem nada a desligar avisa "os relés travam o rearme por 5:00"; os comandos de campo mostram o bloqueio.
- **ANALISAR "sem fazer nada":** os conflitos `cam03.alimentacao` e `sala_k` não tinham conclusão, e a mesma linha pequena voltava a cada toque. Agora o carimbo da nota vira o veredito (`DEDUÇÃO: K3 ›`, `ANALISADO ›`, `SEM CONCLUSÃO ›`, com uma pancada) e a folha da direita mostra a análise: os dois lados com seus cartões e quantas fontes independentes (uma dedução não conta como fonte), e o `NOVO CARTÃO`, a nota do capítulo (`analysis_hints`, duas novas no cap. 2) ou o que falta. Tocar de novo sem cartão novo mostra a mesma resposta, sem nova intenção.
- **Registrador dos sensores da ponte:** carimbava a leitura a cada quadro (duas barras grossas de tinta, saindo para a moldura). Agora cada pena carimba quando o tipo de leitura muda ou a cada 20 s, numa linha livre, terminando no instante que marca; nada sai do papel.
- **Para decidir (Allan):** as contagens (bloqueio, aquecimento) estão em segundos do relógio da missão, que corre 2× no cap. 2: "5:00" dura 2:30 reais.
- **Visto e não mexido:** com a escala de render 0,5 (MetalFX temporal), o texto que muda numa tela fica "fantasma" por ~0,5 s (`settings.gd`); o texto dos cartões do quadro passa da borda do cartão.

### 13/10/2026 — Pontos cegos: memória de vídeo, save, Steam Cloud, .exe, telas grandes, jogador aleatório (pedido do Allan)

- **Memória de vídeo (o mais grave):**
  - as 483 texturas estavam importadas **sem compressão de GPU**: o `detect_3d` do Godot nunca roda em import headless;
  - as 292 texturas CC0 (paredes, pisos, props) estavam **sem mipmaps**, e por isso cintilavam em movimento;
  - medido com a estação rodando: **6.862 MB no cap. 1**, mais que os 4 GB da RTX 2050 do teste de Windows (é também por isso que 4 janelas travavam o Mac);
  - agora: VRAM Compressed + mipmaps (BC1/BC3, BC5 nos mapas de normais, BC7 nos mapas `_arm_`): **2.625 MB** no Mac, cerca de 2 GB esperados em 1080p;
  - texturas dos materiais: de 4,4 GB para 0,87 GB; PSNR médio de 37 dB; as capturas de antes e depois batem;
  - `tools/compress_textures.py` corrige; o `tools/run_tests.sh` o roda antes do import, e o teste `tests/data/test_texture_imports.gd` falha se uma textura 3D entrar sem compressão.
- **Save seguro:** grava num `.tmp`, confere, guarda o anterior como `.bak` e só então troca. Antes, um travamento no meio da gravação apagava a campanha inteira (as noites anteriores e o final oculto). Três testes.
- **Steam Cloud (`docs/STEAM.md`):** o `*` recursivo mandaria `shader_cache/`, `vulkan/` e `logs/` (~200 arquivos, cota de 100). Agora são três caminhos exatos, com o Root Override para o Deck.
- **.exe do Windows:** tinha o ícone e o nome "Godot Engine". Agora tem o ícone e o nome do DEAD AIR, versão 1.0.0.0 (conferido no .exe exportado).
- **Telas grandes:** a interface não escalava; em 1440p ocupava um canto e em 4K ficaria com metade do tamanho. Agora cresce acima de 1080p (×1,33 em 1440p, ×2 em 4K). Em 1080p ou menos, inclusive no Deck, fica igual ao que já foi revisado. O clique nas telas dos consoles continua certo.
- **Build exportado:** o `.pck` novo roda os cinco capítulos sem erro (testado com o binário do Mac).
- **Jogador aleatório:** 750 noites com ações válidas em ordem e horários quaisquer, nenhuma travada e nenhum erro. O teste `tests/scenarios/test_fuzz_nights.gd` mantém 40 delas (~10 s).
- **Conferido e sem problema:** tradução completa (nenhuma chave vazia em EN/PT, nenhuma usada sem texto).
- **Segunda rodada:**
  - **Pausa automática:** perder o foco (Alt+Tab, minimizar), o overlay do Steam e o botão Steam do Deck pausam a noite. Antes, o relógio seguia com ninguém olhando. Desligada em execuções de desenvolvimento.
  - **Créditos e licenças** no menu principal: os avisos que as licenças exigem (Godot e seus componentes, GodotSteam, Dialogue Manager, fontes OFL). Antes, o jogo distribuído não mostrava nenhum.
  - **Tela cheia** na primeira vez que o build exportado abre. Em janela, ela é reduzida se não couber na tela (notebook 1080p com 125%). Conferido com o template de macOS.
  - **Save de outra versão:** é refeito pelas ações registradas (`Sim.replay_state`), em vez de ser descartado. 149 de 150 noites voltaram iguais. O teste `test_save_shape` obriga a subir o `SAVE_VERSION` quando o formato muda.
  - **GPU em repouso:** limite de 240 fps sem V-Sync e de 15 fps com a janela em segundo plano.
  - **Registro de playtest** (`PlaytestLog` → `user://playtests/`, lido por `tools/playtest_report.py`): o que o testador fez, onde ficou parado, o que foi recusado, desempenho e máquina. Ninguém tinha jogado; agora, quando jogarem, eu consigo ver. Instruções no topo do `docs/COMO_JOGAR.md`.
  - **Conferido e sem problema:** um travamento ou uma suspensão não faz o relógio pular (o Godot limita o delta a 0,15 s); a campanha dura até ~4,5 h sem acelerar; o pacote não tem peso morto relevante.
- **Aberto:**
  - desempenho e memória no PC (RTX 2050) e no Steam Deck de verdade. O registro de playtest já mede isso: é só o amigo jogar e mandar a pasta;
  - preset gráfico para o Deck: não dá para escolher sem medir no aparelho.

### 13/10/2026 — Desfecho jogável, a Hellem trabalhando com as mãos e a lanterna na mão (pedido do Allan: "melhorar a jogabilidade, animações, modelagem, experiência do usuário, desfecho")

- **Finais jogáveis do capítulo 5** (`scripts/station/epilogue.gd`, passos em `data/epilogues.json`): antes do cartão, um a dois minutos na estação, com o jogador andando.
  - **Silêncio:** os alto-falantes estalam e se calam; a porta blindada abre para o amanhecer (luz e névoa entrando pelo corredor); a Hellem vai até o vestíbulo e chama; a noite termina quando o operador sai por ali.
  - **No Ar:** as luzes sobem; o Teo e a Hellem ouvem a transmissão; ao encerrar no rádio, a voz do próprio jogador diz o aviso da primeira noite.
  - **Operador:** a Hellem sai sozinha para a luz e a porta fecha; os relógios voltam para as três; a noite termina ao ler as anotações do turno 215 ("você escreveu isto há um minuto").
  - **Antes do Silêncio:** a sala se esvazia de longe para perto (consoles, a Hellem, depois as luzes); sobra o rádio chamando em 147,30, e então nada.
  - Cada espera tem um limite de tempo; o menu de pausa mostra o que o final pede. Três testes novos.
- **A Hellem trabalha com as mãos** (clipes text-to-motion do Meshy no rig dela): cortar a solda, baixar a antena puxando o cabo, apontar a CAM-04, lanterna de verdade na mão (com a luz saindo da lente).
- **O maçarico** (pedidos do Allan: faísca antes do maçarico tocar a solda; maçarico mal encaixado na mão):
  - um kit de oxicorte do Meshy ao lado da porta K-49 (cilindros, reguladores) com mangueira dupla até o maçarico, que contorna a maleta e acompanha o maçarico;
  - ela vira, agacha, pega o maçarico da maleta e, no fim, devolve;
  - ela o segura pelo cabo de verdade (seção medida no modelo), com o bico na ponta certa;
  - a chama acende em meio segundo; faísca e clarão só com o bico a até 3 cm do cordão de solda (medido: o bico fica entre 0 e 5 cm, nunca atravessa); o clarão não estoura mais a chapa.
- **A descida do poço K-49 (cap. 5):** o poço ganhou fundo (2,6 m) e uma escada embaixo da porta; ela sobe no batente, vira de costas e desce; volta pela escada quando termina. Teste novo.
- **A lanterna do jogador** (pedido do Allan: "só aparece a luz"): o braço direito sobe e segura uma lanterna; a luva fecha no cano; o facho sai da lente e acende quando o braço termina de subir.
- **Bugs achados no caminho:**
  - a câmera do jogador afundava para ~0,8 m nos primeiros segundos parado, em todo início de noite;
  - as legendas e os avisos do topo eram posicionados fora da tela (medido: legenda em y = −137);
  - a face de cima da parede do poço piscava contra o piso do arquivo (QA).
- **Câmeras da cidade:** os passos acompanham a velocidade real de quem anda (sem "andar no lugar"); o grupo do Teo esperando respira e olha em volta, em vez de ficar em guarda.
- **Meshy:** kit de oxicorte (~40 créditos) e quatro clipes da Hellem (~65), além dos clipes e objetos do bloco anterior.
- **Correções do inspetor de acabamento** (relatório da outra sessão, 18 pontos):
  - o corpo de colisão da Hellem ficava preso na origem (parede invisível no corredor, e o jogador a atravessava);
  - ela girava até 178° num quadro: agora vira a 4 rad/s;
  - ficava 4 s parada ao chegar (um gesto antigo segurava);
  - na K-49 ela fica de lado para a costura sul, e o bico fica a 0–2 cm do cordão de solda; faísca com histerese (liga a 2 cm, desliga a 5 cm), clarão sem cintilar, um ponto de calor no cordão, e os cordões somem aos poucos quando a porta abre;
  - a caneca fica num tambor ao lado do lugar dela; ela pega, bebe e devolve no mesmo lugar (clipe novo); não bebe mais sentada (o clipe sentado não devolvia a caneca no lugar);
  - a lanterna dela fica presa na alça da mochila; ela tira antes da busca e guarda depois (o mesmo clipe ao contrário, então volta ao mesmo ponto); o facho só acende na mão; sem o agachamento que virava o facho para trás;
  - passadas medidas pelo pé plantado: operador 0,70 m/s andando e 4,24 correndo, Hellem 1,30 / ferida 0,34 / devagar 0,18; o jogador anda a 1,8 m/s (era 2,1);
  - lanterna do jogador: vidro da lente aceso, cotovelo dobrado e a mão com um leve atraso em relação aos olhos.
- **Segunda rodada do inspetor (o meu, 18 achados), também corrigida:**
  - lanterna do jogador: a cabeça dela aparece a 70 % da metade de baixo da tela em qualquer campo de visão (estava fora do quadro); a luva fecha num punho em volta do cano (ossos de dedos cortados dos vértices da luva, `scripts/station/hand_rig.gd`, a mesma técnica das mãos da Hellem); recua o braço diante de uma parede em vez de atravessá-la;
  - maçarico: só acende depois que ela ajoelha e com o bico a menos de 10 cm do cordão (estalo e faísca do acendedor); ajoelhar e levantar com 0,9 s de transição; a faísca desliga a 3,5 cm (o comprimento da chama); a mangueira atualiza depois do esqueleto; a folha da porta só abre quando ela sai do arco dela;
  - ela vira no lugar dando passos (os clipes de virar do operador, mesmo esqueleto), a ~90°/s;
  - escada: mãos presas aos montantes por IK (a animação era de escada inclinada e enfiava as mãos na parede), escada mais larga, e no fundo ela segue por uma passagem em direção à linha K, em vez de sumir no meio do poço; luzes do poço fora do caminho dela;
  - final "Silêncio": ela desvia do jogador no corredor (passa a 0,73 m); a luz do amanhecer não faz mais a mancha preta no chão.
- **Experiência do usuário:** no primeiro "Novo turno" o jogo pergunta se o jogador quer o objetivo na tela; o capítulo 1 ganhou a nota de abertura.
- **Montar e sair da escada do poço K-49** (pedido do Allan): a animação "Ladder Climb Finish" da biblioteca do Meshy no rig dela; de trás para frente para montar (de pé no batente, de costas para o poço, mãos nos montantes, o passo para trás e para baixo) e normal para sair ao voltar. Feita para uma escada a 1 m da borda, o passo foi encurtado para a do poço; cada troca de animação mantém o quadril no lugar (medido: nada salta mais que o movimento normal). Uma tentativa de gerar a montagem por texto (13 créditos) saiu errada e ficou só no `assets_src`.

### 13/10/2026 — O braço do robô encaixado e trabalhando na frente da câmera (pedido do Allan)

- **Encaixe:** a base redonda do modelo sobrava para fora do deck. Ela foi tirada, e o ombro fica num colar giratório na borda direita do deck (0,17; 0,36; 0,12).
- **Tamanho:** o braço está **60% maior** (escala 0,40, alcance de 0,88 m).
- **Repouso:** dobrado sobre a traseira, com a garra pendurada (`_rest`), fora da imagem da câmera. Antes, a garra parava ao lado da lente.
- **Proteção (`_guard`):** a garra não entra em paredes, no chão, no casco nem na cabeça da câmera. Um alvo atrás de algo é recuado para 5 cm antes do obstáculo.
- **Trabalho visível:**
  - o robô se aproxima até o alvo ficar ao alcance e um pouco à direita do centro (`approach`), e a cabeça da câmera vira para ele;
  - **a garra pega o volante da V-3 e o gira em quatro puxadas** (`crank`). A válvula agora fica deitada sobre um cano em suportes, a 0,45 m, com o volante virado para o túnel;
  - a garra **puxa a tampa da VS-N1** pelo trinco e **levanta a veneziana** pela alça (`pull`).
- **Luz:** os faróis do robô não iluminam mais o braço, que estourava em branco junto da lente. Uma luz fraca só dele mostra a forma.
- **Trailer de 60 s refeito** com as novas tomadas (`valve`, `junction`, `port`, `place`).
- 260 testes passando. Sem créditos.

### 13/10/2026 — Trailer de 60 segundos (pedido do Allan)

- `~/Downloads/DEAD_AIR_trailer_60s.mp4`: 1 min, 1080p, 30 fps; volume médio de -22 dB e pico de -2,3 dB.
- Cortes rápidos de 1,6 a 3 s, com todas as tomadas regravadas com o que há de novo:
  1. a tela inicial com a figura na porta;
  2. corredor, rádio, CAM-01, CAM-02 com chuva, a anomalia da CAM-03 e o quadro de sinais;
  3. a Hellem bebendo, o volante da V-3 girando, a veneziana subindo sobre a rachadura do P2, o farol virando visão noturna e o braço do robô pondo um repetidor no chão;
  4. o grupo do Teo forçando o bonde, a CAM-04, o bonde em chamas e a linha do tempo;
  5. a K-49 sendo cortada, a cicatriz, o laboratório, a CAM-03 com você de costas, o cabo K cortado, o amplificador e o Eco;
  6. cinco cartelas entre os atos, com chiado, estalo de fita e uma batida grave; "DEAD AIR" no fim.
- **Gravação:** `tools/trailer_record.sh [-j N] [tomadas]` grava várias tomadas ao mesmo tempo, uma janela do Godot por tomada. O padrão é **2 janelas**, porque com 4 o Mac fica sem memória (Allan).
- **Montagem:** `tools/trailer_assemble60.sh`.
- **Novas opções em `dev/trailer.gd`:** tomadas `valve`, `port`, `place`, `cam01` e `cam02`; `--dolly` (câmera fixa que anda), `--fill` (luz para o robô na galeria) e `--lean=robot` (aproxima a tela do robô).

### 13/10/2026 — Acabamento do capítulo 5 (fim da revisão capítulo por capítulo)

Revisão por captura (`dev/out/ch5/`), com `qa_world` zerado na estação e no túnel:
- a sala de rádio quando o ENSAIO fala;
- a CAM-03 mostrando a própria sala, com o operador de costas;
- a página do turno 215 na mesa do rádio;
- o arquivo com a porta K-49;
- a caixa do cabo K no poço, inteira e cortada (o cabo de baixo cai);
- o amplificador AP-49 vermelho na sala apagada;
- o robô diante do disjuntor do laboratório e o laboratório apagando quando ele o puxa;
- os quatro finais com o novo relatório do turno.

Nada quebrado na parte visual. Os textos e a ordem das revelações são da outra sessão. Com isso, a revisão de acabamento dos capítulos 1 a 5 está completa.

### 13/10/2026 — Acabamento do capítulo 4: o robô e o túnel ganham movimento (divisão com a outra sessão, itens a–g)

Revisão por captura do capítulo 4 (`dev/out/ch4/`). Os itens a–g da auditoria são os arquivos de robô, galeria e túnel:
- **(a) Braço do robô (antes um bloco rígido):**
  - O Meshy Auto Split separou base, braço inferior, braço superior, punho e **três garras**, montados com `dev/articulate` (`robot_arm.scn`).
  - O braço é resolvido como um guindaste (`RobotBody._solve`): a torre gira para o alvo, ombro e cotovelo levam o punho até onde a garra alcança, e o punho dá o ângulo da garra.
  - **E** estica o braço até o alvo, abre e fecha a garra. **G** põe o repetidor no chão ao lado da esteira direita (ele aparece pendurado na garra) ou o recolhe.
  - A fita-mestra sai da mesa na garra e vai para casa nela.
- **Esteiras:** as 6 rodas, os 4 roletes e as 4 rodas dentadas giram com o chão sob cada esteira (`robot_chassis.scn`); numa curva no lugar, as esteiras giram ao contrário uma da outra. A borracha da esteira em si não rola: está colada na carcaça no modelo.
- **(b) Válvula V-3:** refeita no modo realista (antes era T2). O volante vermelho foi separado e dá **duas voltas** quando o robô a abre (antes a válvula inteira tremia ±1,5°). Ela fica em pé sobre os flanges, com a linha de dreno no eixo deles.
- **(c) Caixa VS-N1:** refeita realista; a **tampa abre nas dobradiças** quando o robô copia o registro. **Janela de inspeção:** era uma placa opaca encostada no concreto. Agora há um vão na parede, um vidro turvo com moldura e uma **veneziana de aço que sobe** quando o robô trabalha nela.
- **(d) Repetidores e fita:** não aparecem nem somem mais do nada. O repetidor surge no chão quando a garra o solta, no lugar onde ela soltou, e some quando a garra fecha sobre ele (`LineKSet.expect_drop`/`dropped`/`expect_pick`/`picked`). A fita fica na mesa até a garra chegar.
- **(e) Pilar P2:** as "rachaduras" eram duas barras pretas. Agora são uma fratura ramificada procedural, projetada na face do pilar, que sobe da linha d'água e aparece pela janela na câmera do robô.
- **(f) Plataforma da Linha K:** os três clones do operador viraram o Teo e duas sobreviventes, com as animações do operador (`AuroraStreet._borrow_clips`) e cada um num momento diferente da respiração.
- **(g) Verga da rampa:** a interseção era proposital, dentro da parede (`qa_embed_ok`).
- **Ferramentas:**
  - `dev/articulate` ganhou `not_box(...)` e `"strays"` (triângulos sem dono que ficavam flutuando);
  - `dev/tunnel_view` aceita `--flag=chave=valor`;
  - `--robotdo=repeater|interact` executa a ação do robô para captura.
- `qa_world` zerado no túnel e na estação nos capítulos 1, 2 e 4.
- **Créditos:** 118 (2 conceitos, 2 modelos realistas e 4 cortes). Saldo: 1.770.
- **Testes:** 250 de 251 passando. A falha é `test_power_rows_switch_loads_and_trip`, na área da outra sessão (UI e simulação com mudanças ainda sem commit).

### 13/10/2026 — Acabamento do capítulo 3

Revisão por captura (em `dev/out/ch3/`), com `qa_world` zerado na estação e na Rua Aurora. Itens:
- a CAM-04 pulando entre o bonde inteiro e o bonde em chamas, e a pista R1 registrada ao olhar;
- a rua em cor nos quatro quadros, com o grupo do Teo forçando a porta, o arco, o incêndio, a carcaça e a outra Hellem passando;
- a parede da linha do tempo;
- os relés SE-07, SE-03 e portão do pátio, e o quadro de sinais com os conflitos da Rua Aurora;
- o rádio com o Teo em 151,10;
- a Hellem forçando a gaveta do turno 214 (a gaveta abre cheia de anotações) e indo olhar a CAM-04;
- os cinco finais.

Tudo funcionou. Uma correção pequena: a faísca do arco elétrico nascia acesa e só se apagava no primeiro quadro da rua; agora nasce apagada.

**Nota:** o arquivo de aço não é um console com vista própria (abre o documento ao ser usado), e a tarefa "olhar a CAM-04" só existe depois que o Teo dá a localização (`teo.located`). 242 testes passando. Sem créditos.

### 13/10/2026 — Acabamento do capítulo 2

Revisão por captura do que é próprio do capítulo 2 (em `dev/out/ch2/`), com a inspeção de cenários (`qa_world`) zerada na estação e no túnel:
- a Hellem em casa, sentada (inclinada sobre os joelhos, sem atravessar a cadeira), segurando o alimentador B no painel e seguindo o cabo K com a lanterna;
- a porta K-49;
- o registrador de carga e o painel com os alimentadores;
- a Sala K pela câmera do robô (duto, rack e fusível);
- os três finais.

Corrigido:
- **Etiqueta do cabo K (pista K4):** era uma tirinha de 16 × 7 cm vista de lado, e o texto, com letras de 2 cm, transbordava para a viga ao lado. Agora é uma **plaqueta de latão de 32 × 12 cm pendurada num arame**, gravada dos dois lados, que se lê do corredor.
- **Robô na Sala K:** a cabeça mirava a 1,2 m, onde ninguém via o fusível, que fica na parede sul entre 0,7 e 1,26 m. Agora ela enquadra a caixa com o rótulo "FUSÍVEL K".
- **Capturas:** com `--view`, o mouse do Allan mexe na câmera do jogador quando a janela de captura está em foco, e um Esc chegou a abrir a pausa. Para cenas, usar `--cam` (fixa).
- 242 testes passando. Sem créditos.

### 13/10/2026 — Acabamento do capítulo 1 (pedido do Allan: "começa a revisão pelo capítulo 1")

Revisão por captura de tudo o que o capítulo 1 mostra: as 5 salas e o corredor de dois ângulos, os 11 consoles em foco, as 3 câmeras de perto, o robô em cada alvo do túnel, as 3 chegadas da Hellem e os 4 finais (em `dev/out/ch1/`). A inspeção de cenários (`qa_world`) passou sem problemas na estação, na ponte, no pátio, no metrô e no túnel. Corrigido:
- **Quadro de sinais:**
  - os barbantes passavam por cima dos cartões e riscavam o texto; agora passam por trás, com os alfinetes por cima;
  - o quadro vazio era tinta marrom sobre cortiça marrom; agora são um cartão e um bilhete amarelo presos;
  - o título não fica mais embaixo da fita;
  - a folha diz o que fazer antes de escolher um cartão.
- **Notas de turno:** não dava para ler. A mira na bancada pegava sempre o rádio, que agora só responde sobre o painel.
- **Painel de energia:** a lista de cargas entrava nas curvas do tubo; ela ficou dentro do vidro e ganhou barra de rolagem em fósforo, que vale para todas as telas.
- **Deck de fitas:** a vista ficava torta, com o monitor de lado; agora fica de frente para o vidro medido.
- **Oficina:** o piso antiderrapante formava uma grade de bolinhas no chão inteiro e foi trocado por concreto sujo de óleo. Ela ganhou uma estante de peças, um caixote e uma caixa de força. **Sala de rádio:** uma estante de registros no canto vazio.
- **Robô (importante):**
  - perto da parede, o farol estourava a imagem num disco branco, e a válvula V-3, a caixa VS-N1 e a janela do pilar P2 não apareciam;
  - agora a luz se ajusta à distância, como o íris automático de uma câmera;
  - a cabeça inclina para enquadrar o alvo próximo.
- **CAM-01:** o nome aparecia cortado ("PONTE NORTE L") e agora é "PONTE N. LESTE".
- **Cartão de final:** ganhou o estilo do menu, com "NOITE 1 — A PONTE NORTE", o desfecho grande em stencil e os mesmos botões de texto. O botão do menu virou `MenuTheme.entry_button`.
- **Ficou para a outra sessão** (ela está mexendo nos sets da cidade): na CAM-02, o vagão do pátio aparece como um bloco branco liso.
- 236 testes passando. Sem créditos.

### 12/10/2026 — Trailer das duas sessões (pedido do Allan)

- `~/Downloads/DEAD_AIR_trailer.mp4`: 1min49s, 1080p, 30 fps, H.264 + AAC; volume médio de -23 dB e pico de -2,5 dB.
- Sequência:
  1. a tela inicial, com a figura aparecendo na porta;
  2. cartela "ESTAÇÃO RK-7";
  3. corredor, rádio, anomalia na CAM-03 e teste de lâmpadas do quadro da rede;
  4. cartela "CADA SINAL TEM UMA CAUSA.";
  5. a Hellem bebendo na cadeira e o robô passando do farol para a visão noturna;
  6. cartela "A MESMA RUA. DUAS NOITES.";
  7. o bonde em chamas na CAM-04, que pula para a versão intacta, e a parede da linha do tempo;
  8. cartela "ALGUÉM CORTOU A LINHA K.";
  9. a Hellem cortando a porta K-49, a caixa do cabo K cortada no poço, a cicatriz, o laboratório 49/K pelo robô, a CAM-03, o amplificador AP-49 brilhando na sala escura, "No Ar" e o Eco na sala vazia;
  10. cartela "ALGUÉM AINDA ESTÁ OUVINDO." e "DEAD AIR".
- O áudio é o do próprio jogo em cada tomada, mais um zumbido grave contínuo e um chiado de rádio na entrada de cada cartela.
- Corrigido no caminho: na pose de dev em loop, o gole da Hellem não seguia o clipe; nas tomadas com câmera de cinema, o corpo do operador entrava na frente (agora fica escondido).
- Regravado com os modelos novos da outra sessão: a caixa do cabo K, o amplificador e o grupo do Teo na CAM-04. A vista livre do grupo (`set_view`) ficou de fora: fora do filtro da câmera, os personagens aparecem brancos e lavados.

### 12/10/2026 — Acabamento: o idle do operador e a Hellem sentando e bebendo (pedidos do Allan)

- **Operador:** o clipe "Idle" do rig era uma postura de guarda, medida no esqueleto:
  - um pé 50 cm à frente do outro;
  - o quadril virado 43°;
  - o tronco girando de -56° a +99° a cada 4 s.
  - Parado, ele agora usa o idle de respiração, com os pés lado a lado e de frente.
  - Os olhos tiram a maior parte do balanço lento quando ele está parado; andando, o balanço natural continua.
  - Os braços nos consoles mantêm a pose parada que já estava encaixada.
- **Hellem sentada:** a mochila entrava de 3 a 8 cm no encosto da cadeira.
  - O novo teste `test_hellem_body` torna a cadeira sólida a partir da própria malha e testa esferas nos ossos e na mochila contra paredes, móveis e a cadeira.
  - Ela agora senta mais à frente em cada clipe, com o quadril a 9–10 cm do assento (sem flutuar), e nada atravessa, nem ao sentar ou levantar.
- **O gole:** a caneca não encaixava na mão e o gesto não parecia beber.
  - Os clipes foram feitos para outro corpo: a mão parava a 23 cm da boca, acima do rosto, e o gole em pé usa a mão **esquerda** (a caneca estava na direita).
  - Agora a caneca vai na mão que bebe.
  - Durante o gole, um IK no braço leva a borda até o lábio de baixo, e a caneca inclina até 45°.
  - Fora do gole, a caneca fica de pé na mão.
  - Os testes conferem a borda nos lábios, a inclinação e a caneca de pé.
- Para captura: `--hellem=sit:<clip>@<segundos>` congela a pose num momento do clipe.
- **233 testes passando.** Sem créditos.

### 13/10/2026 — Fase 5 começou: versões Windows/Linux, Steam e a loja (pedido do Allan)

- **Meshy:** a conta 1 renovou com 2.000 créditos. A chave nova que o Allan mandou é da conta 1, e substituiu a antiga em `.env` e em `.claude/settings.local.json`. Duas chaves da mesma conta contariam os créditos duas vezes.
  - Gastos: 136 créditos. Saldo: conta 1 = 1.880, conta 2 = 13.
  - **Grupo do Teo:** mais 2 sobreviventes, o paciente idoso de sobretudo e pijama e o maqueiro jovem com a bolsa. Agora o grupo é o Teo mais 3 sobreviventes, sem nenhuma cópia do operador.
  - **Alicate da K-49:** virou modelo realista do Meshy.
- **Downloads aprovados pelo Allan:**
  - templates de exportação do Godot 4.6.2 (1,25 GB, hash SHA-512 oficial conferido), instalados em `~/Library/Application Support/Godot/export_templates/4.6.2.stable`;
  - GodotSteam GDExtension 4.23.1 (17 MB), em `addons/godotsteam`, só com Windows 64, Linux 64 e macOS.
- **Versões do jogo:** `export_presets.cfg`, com Windows x86_64 e Linux x86_64. Ficam de fora `dev/`, `tests/` e GUT. As duas exportam sem erro, e o pacote rodou sem nada faltando. Saída em `builds/`, que não vai para o git.
- **Steam** (`SteamService`, autoload):
  - 14 conquistas em `data/steam.json`, ligadas aos finais reais de cada noite, mais uma para os quatro finais;
  - status para amigos ("Noite 3 · 03:12");
  - teclado flutuante do Steam Deck no campo do nome;
  - só é ativada no jogo exportado. O app ainda é o 480, o de teste da Valve.
  - Teste novo: `test_steam_achievements`.
- **Steam Deck:** testado a 1280×800. O menu e os consoles ficam legíveis, e o controle já cobria todas as ações.
- **Ícone** (`assets/icon.png`): a onda do rádio morrendo numa linha reta, no CRT verde. A abertura do jogo é preta.
- **Loja** (`docs/STEAM.md`):
  - textos em PT e EN;
  - a divulgação de IA;
  - sugestões para a classificação etária;
  - requisitos e tags;
  - as 14 conquistas com nomes PT/EN;
  - os passos do Steamworks.
- **Artes** (`dev/out/store/`): todas nos tamanhos oficiais, renderizadas da sala de rádio do menu.
  - Capas: header, small, main, vertical e da biblioteca.
  - Fundo da página, hero e logo com transparência.
  - 7 capturas 1920×1080, sem avisos na tela (opção nova de captura: `--clean=1`).
- **242 testes passando.**

### 13/10/2026 — Mão da Hellem, chuva e fogo em shader e acabamentos (pedido do Allan)

Pedido do Allan: "a mulher que bebe tem que separar a mão dela na hora que ela bebe pra segurar o negócio direito e levar até a boca natural e realista; e fazer o que falta melhorar; a chuva e o fogo por shaders".
- **Mão da Hellem:** o rig do Meshy não tem dedos (cada mão é um osso só, com os dedos retos do A-pose).
  - Agora cada mão ganha 3 ossos ao iniciar: os dedos em duas falanges e o polegar, separados dos vértices da mão, com 1 cm de transição em cada junta.
  - A caneca fica logo abaixo dos nós dos dedos. Os dedos fecham em volta da lateral, e o polegar fica do outro lado, nunca por cima da boca da caneca.
  - A pegada foi medida pelo `dev/grip_probe`, que testa cada curvatura e giro do polegar e escolhe o que deixa mais pele na superfície da caneca e menos pele dentro dela.
  - A mão também fecha na lanterna, e em repouso fica levemente curvada.
  - Teste novo: `test_hellem_hands`.
- **Chuva em shader** (`rain_layer.gdshader`): camadas presas à câmera de cada cenário (ponte, pátio, Linha Norte), em 5 profundidades.
  - Os pingos pegam a luz do que está atrás: brilham contra postes e paredes iluminadas e somem no escuro.
  - O iluminador infravermelho da câmera acende os pingos mais próximos.
  - A chuva respeita a área de cada cenário.
  - Anéis de gota no chão molhado da ponte e do pátio (`rain_ripples.gdshader`).
- **Fogo em shader** (`fire.gdshader`): o bonde da CAM-04 queima em línguas de fogo feitas de ruído turbulento, com cor de corpo quente, cinco trechos ao longo do bonde.
  - Fumaça em shader (`smoke.gdshader`), iluminada por baixo pelo fogo; cinza, quando só sobra a carcaça.
- **Desempenho:** nas comparações alternadas no banco de câmeras do cap. 1, a chuva e o fogo em shader ficaram tão rápidos quanto as partículas que substituíram, ou mais.
- **Água do canal** sob a ponte (`canal_water.gdshader`): quase um espelho, com ondulação, reflexos em espaço de tela e anéis de chuva.
  - Ela fica parada no quadro congelado da CAM-01 e volta a andar no final oculto.
  - Custo: cerca de 0,1 ms.
- **Alicate isolado** (feito no Godot): fica pendurado no poço da K-49, ao lado da caixa do cabo, e cai no chão do arquivo depois do corte.
- **Inspeção (`qa_world`):** a estação nos caps. 4 e 5 tinha 66 problemas na galeria K e agora tem 0.
  - Os problemas eram faces de chão e parede no mesmo plano.
  - Um deles se via: uma faixa piscando no batente do laboratório.
- **CAM-02:** o vagão tombado era um bloco branco chapado sob o infravermelho. Os vagões do pátio ficaram sujos e foscos, e agora aparecem as nervuras e a ferrugem.
- `set_view --color=1` tira o brilho de visão noturna das pessoas, para vistas coloridas.
- **236 testes passando.**

### 12/10/2026 — Os créditos de outubro até o fim: o que faltava nos capítulos 2, 3 e 5 (pedido do Allan)

Pedido do Allan: "faça tudo até acabar os créditos". Foram 294 créditos, com 6 modelos aproveitados e 1 rejeitado (detalhes em `ASSET_LIST.md`). Capturas em `dev/out/gen/`.
- **Cap. 5, poço da K-49:** o cabo K agora desce pela parede através de uma caixa de junção de ferro fundido (Meshy). Quando o jogador corta, saem faíscas e o pedaço de baixo se solta e cai pelo poço. Antes era só um cano, e nada mudava na cena.
- **Cap. 5, amplificador de antena "AP-49":** fica num suporte de cantoneira ao lado do rádio, com o cabo coaxial subindo pela parede.
  - O mostrador e as três lâmpadas foram medidos com `dev/fit_overlays`.
  - Com o amplificador ligado, acende POWER. Com a transmissão no ar, acendem TX e MOD (esta pisca com a voz), e o ponteiro sobe; no Eco, ele luta.
  - Ligar o amplificador sem apagar a estação derruba o disjuntor (é a regra do jogo); por isso, no ar, a sala só tem a luz dele.
- **Cap. 3, grupo do Teo:** o Teo (de jaleco, jaqueta e rádio no peito) lidera a fila, e uma sobrevivente de capa vermelha aparece no grupo. Antes eram 8 cópias do operador.
  - As animações são as do operador (mesmo esqueleto de 24 ossos), com o quadril escalado pela altura de cada corpo, para ninguém andar flutuando.
- **Cap. 2, Sala K:** o rack do retransmissor com o gravador de rolo (os rolos giram enquanto a Linha K vive e param quando ela é cortada) e a caixa do fusível K, cuja alça sai uns 9 cm quando o K é cortado.
  - A alça foi separada no Godot, porque a conta não tinha crédito para o corte em partes.
  - Corrigido: a luminária da Sala K sombreava a própria luz e deixava uma mancha preta e serrilhada no chão. Isso já existia antes.
- **Rejeitado:** o alicate isolado (text-to-3d) saiu com a forma errada e sem textura, e não havia crédito para outra tentativa. O corte do cabo continua sem ferramenta visível.
- `dev/tunnel_view` aceita `--flag=`.
- **233 testes passando.** A inspeção de cenários (`qa_world`) não acha problemas na estação nem no túnel, nos caps. 2, 4 e 5.

### 12/10/2026 — As capturas que faltavam do capítulo 5 (e o que elas mostraram)

Pedido do Allan: "faça as capturas que faltaram". Todas em `dev/out/extra/`, olhadas uma a uma.
- **Porta K-49** (`k49_cutting`, `k49_open`): a Hellem corta as soldas com faíscas e o poço aparece com o cabo K e a escada.
  - Corrigido: ela tentava cortar parada atrás da estante deslizada, e as faíscas nunca apareciam. Ela agora tem um ponto próprio na porta.
  - Corrigido: o poço era preto; ganhou a lâmpada vermelha da Linha K.
- **Cicatriz da Hellem** (`scar_close`, `scar_play`): um corte vermelho em diagonal na bochecha esquerda.
  - **Corrigido: a cicatriz nunca aparecia.** Ela estava presa ao osso `headfront`, que fica no queixo, e ia parar embaixo da mandíbula, dentro da pele.
  - Agora é uma fita afinada nas pontas, assentada nos triângulos do rosto por raios e carregada pelo osso da cabeça. Ela acompanha a curva da bochecha.
  - No plano normal de jogo fica discreta, como um corte de 4 cm deve ficar.
- **"No Ar"**:
  - `noar_radio`: o rádio com "NO AR — todas as frequências", o domínio do ENSAIO em 2/5 e a estação apagada;
  - `noar_room`: a sala escura com o rádio à luz da lanterna;
  - `noar_eco`: às 04:12, a última fala da Hellem ("estou feliz que foi você no rádio");
  - `noar_end`: a cartela "NO AR".
  - Não é bug: tocar a fita do deck gasta 2 minutos de jogo.
- **Laboratório 49/K de perto** (`lab_view1`, `lab_view2`, `lab_console`, `lab_projector`, `lab_breaker`, `lab_breaker_cut`): estantes, o console RK-7, a mesa com a fita-mestra, o projetor no carrinho com o slide na parede e o disjuntor. Ao puxar o disjuntor, o laboratório apaga.
  - **Corrigido: o disjuntor ficava 1,3 m atrás do carrinho do projetor.** O carrinho enchia a câmera do robô e não sobrava lugar para ele parar. O disjuntor foi para a parte norte da mesma parede.
  - **Corrigido: o robô atravessava os móveis do laboratório.** Console, mesa, estantes, carrinho e cadeira ganharam colisão de caixa, e a cadeira foi afastada da frente do console.
  - Testes novos: há espaço para o robô na frente de cada alvo do laboratório e do disjuntor, sem nada no caminho; com o disjuntor no lugar antigo, o teste falha.
- Argumentos novos: `--cam=...,fov` e `--torch=on` (tabela acima).
- **231 testes meus passando.** O único que falha agora é `test_hellem_body.gd`, novo, da outra sessão, que está mexendo na Hellem (sentar com colisão e o gole d'água).

### 12/10/2026 — Lâmpada da câmera do robô e o quadro da rede novo (pedidos do Allan)

- **Robô:** a lampadinha redonda ao lado da lente agora é a luz.
  - Medi o vidro e a lente na malha da cabeça. O vidro acende por cima da lâmpada do modelo, e o facho sai dela.
  - A câmera do robô desceu 6,6 cm, para dentro da lente.
  - A tecla **L** alterna entre três estados:
    - **farol:** facho branco, alcance de 12 m;
    - **visão noturna:** a lâmpada brilha vermelho fraco e a tela fica verde, mais larga, porém curta (8 m) e granulada; gasta 15% em vez de 50%;
    - **apagada.**
  - O estado vai para a simulação (`robot.infrared`) e para o save; saves antigos continuam valendo.
  - Para captura: `--robot=x,z,yaw,0|1|2`.
- **Quadro "REDE DA CIDADE · ESTADO"** (sala de energia): era uma placa lisa e virou um modelo realista do Meshy.
  - São 5 lâmpadas piloto com plaquinhas, o diagrama da rede, um voltímetro e um botão de teste vermelho com aro.
  - As lentes acendem: verde nos setores com energia, vermelho no N2 e no L1, com um pouco de luz no painel.
  - As plaquinhas, medidas com `dev/fit_overlays`, mostram o setor e o estado.
  - Uma fita de etiquetadora colada ao lado do N2 diz "SEM ENERGIA desde D1 23:48".
  - **Ao usar o quadro, o botão afunda e as cinco lâmpadas acendem brancas** (as lâmpadas estão boas); depois o N2 e o L1 voltam ao vermelho.
  - Lentes e botão foram medidos por perfis de profundidade na malha.
  - Para captura: `--lamptest`.
- `Console.part_transform` (estático) serve para encaixar peças em qualquer nó, e o menu passou a usá-lo.
- Capturas: `dev/out/grid_board_room.png`, `grid_board_test.png`, `robot_feed_1.png` (farol) e `robot_feed_2.png` (visão noturna).
- **229 testes passando.** Créditos: 39 (conceito 9 + modelo 30). Saldo: 309.

### 12/10/2026 — Tela inicial nova e a história seguindo sozinha (pedido do Allan)

- **Sem escolha de capítulo:**
  - o `SaveSystem` guarda a próxima noite (`_next` no `campaign.json`);
  - **Continuar** retoma o save da noite em andamento ou começa a noite seguinte ("Noite 3 — A Cidade Impossível");
  - **Novo turno** pergunta antes de apagar a semana e recomeça na noite 1;
  - no fim de cada noite, o cartão oferece "Seguir para a próxima noite" (depois da 5ª: "Começar a semana de novo");
  - as notas "Fim do protótipo do capítulo N" viraram fins de noite ("Fim da quarta noite. Falta uma.");
  - campanhas antigas continuam na primeira noite não terminada.
- **Cenário do menu** (`MenuBackdrop`), a sala de rádio às 4 da manhã:
  - o RK-7 sob um pendente que balança;
  - a **cadeira do operador** vazia (nova, do Meshy, realista; o assento gira sozinho e range ao voltar);
  - as duas telas no vidro medido, como no jogo: um osciloscópio com o chiado da portadora e a outra digitando "147,30 MHz / SEM PORTADORA", "TURNO 214", o nome do jogador, "VOCÊ AINDA ESTÁ AÍ", "04:12";
  - uma porta no fundo para um corredor escuro, com só uma luz vermelha.
  - De tempos em tempos (primeira vez aos 14 s):
    - a lâmpada falha e o chiado sobe;
    - **alguém aparece parado na porta**, em silhueta contra o vermelho;
    - o osciloscópio pega uma voz e as telas perdem sinal;
    - o título treme;
    - na falha seguinte, a figura some. Nada ataca.
  - A câmera se aproxima bem devagar, por trás da cadeira.
- **Menu:**
  - título "DEAD AIR" que "rasga" de vez em quando, frase "Alguém ainda está ouvindo." e leitura verde do rádio;
  - itens em texto: Continuar (com a noite), Novo turno, Manual da estação, Configurações e Sair;
  - "De turno: {nome}" com "Trocar nome" no rodapé;
  - fade do preto na entrada e estática na saída;
  - Configurações centralizadas à esquerda.
- Capturas olhadas: `dev/out/menu_5.png`, `menu_fig.png` (figura na porta), `menu_settings.png`, `menu_confirm.png`, `menu_name.png` e `ending.png`. Argumentos de dev do menu: `--figure`, `--confirm`, `--name`, `--settings`.
- **228 testes passando** (8 novos, de progressão; eles põem o save real de lado e devolvem). Créditos: ~49 (cadeira: conceito, modelo realista com quads e Auto Split). Saldo: 348.

### 12/10/2026 — Os 6 objetos do T2 refeitos no modo realista (aprovado pelo Allan)

- Painel de energia, consoles do robô e do rádio, porta blindada, banco de câmeras e porta do elevador (CAM-03) foram gerados de novo no **modo realista** (`latest`), a partir dos mesmos conceitos. Usei **malha em quadrados** (`topology: quad`, 12–30 mil faces), que não "amassa" como a de triângulos: índice de 1,4–3,0°.
- As peças móveis saíram do Auto Split:
  - as 10 chaves e a alavanca do disjuntor (recortadas da peça do painel por região + `proud`);
  - as alavancas do robô;
  - a sintonia do rádio;
  - o volante da porta;
  - o joystick;
  - a folha do elevador, com um vão aberto atrás (`holes`) para a cabine escura aparecer.
- Todos os mostradores, lâmpadas e telas foram reencaixados (`dev/fit_overlays`, folga p95 ≤ 2,3 mm). Os modelos foram deslocados para o fundo continuar na parede, e microfone, fone e prancheta subiram para a nova bancada do rádio (0,735 m). O texto da tela do 2º RK-7 do laboratório acompanha o vidro novo.
- **220 testes passando.** Créditos: 240 (6 modelos e 6 cortes).

### 12/10/2026 — Fase 4: Capítulo 5 "Dead Air", o final (só código, sem créditos)

Design em `docs/CHAPTER_05.md`. Pedido do Allan: "faça o 5, ele tem que ser o melhor em tudo".
- **Simulação:**
  - herança de **todos** os capítulos (`carry_all` + `after_carry`): o ENSAIO recita a escolha real de cada noite (20 falas, uma por desfecho possível de cada capítulo, e uma genérica sem campanha);
  - a negociação (`debate`): cinco afirmações ao longo da noite (E1–E5), respondidas pelo rádio com provas; prova certa derruba o domínio do ENSAIO (`ensaio.hold`, 5 → 0); prova que passou pela Linha K é **queimada** ("isso passou por mim"); prova limpa mas errada é desviada;
  - provas da campanha (C1–C6) e da própria noite (F1 Teo ao vivo, F2 gaveta aberta, F3 fita nova, F5/F6 Hellem): sem campanha dá para zerar o domínio, mas o final oculto exige as cinco peças guardadas;
  - atos da estação (`acts`): cortar o cabo K no poço, transmitir em todas as frequências (amplificador de 6 U), enviar ao quadro de D1 23:46 durante o Eco;
  - o ENSAIO prevê o console em que o jogador senta (`operator.focus`), liga com a voz da Hellem em 147,30, derruba o disjuntor a cada corte e corta a transmissão no Eco se ainda tiver domínio;
  - Hellem presente, ausente (liga da faixa do Teo) ou descendo pelo poço (fica na Linha K se o Eco a pegar); robô perdido no cap. 4 → doca vazia;
  - desfechos decididos **depois** do Eco (`resolve_at_end`): Antes do Silêncio, Silêncio, No Ar, Operador.
- **Estação:**
  - a voz do ENSAIO no registro do rádio e na legenda com o nome do jogador, e as luzes falhando quando ele fala;
  - o menu "RESPONDER AO ENSAIO", o domínio, "TRANSMITIR A VERDADE" e "ENVIAR AO QUADRO DE D1";
  - a CAM-03 mostrando a própria Sala de Rádio, com o jogador de costas;
  - "Turno 215" na mesa, a gaveta aberta, o cabo K que o jogador corta com as mãos;
  - o disjuntor do laboratório baixando e o laboratório apagando;
  - o quadro da CAM-01 voltando a andar no final oculto;
  - a cartela final com epílogo.
- **Testes:** 220 passando (20 de cenário e 9 de integração do capítulo 5).
- **Capturas olhadas** (`dev/out/m03`, `m04`, `m05`), e o que elas mostraram foi corrigido:
  - **o robô atravessava o chão de todos os corredores da galeria K** quando ela fica embaixo da estação (os túneis eram posicionados em coordenadas globais; só as junções estavam certas). O teste agora mede o piso no meio de cada túnel;
  - dentro do laboratório o robô "saía" da Linha K (a sala não fazia parte do grafo) e o sinal voltava à fórmula do túnel de serviço;
  - fogo e fumaça do bonde eram quadrados duros (agora sprites redondos e macios);
  - fotos da linha do tempo cobriam o texto das fichas; legendas não quebravam linha;
  - o mapa do robô cobria um terço da imagem (agora fica num canto).
  - **Funcionando, visto nas capturas:**
    - CAM-04 com as duas versões e o carimbo embaralhado;
    - a parede da linha do tempo com os quadros impressos;
    - a galeria pela câmera do robô;
    - o laboratório transmitindo o vídeo pela corrente de repetidores;
    - o ENSAIO falando com o nome do jogador;
    - a CAM-03 vendo a Sala de Rádio;
    - a cartela de "Antes do Silêncio" depois de uma campanha completa simulada.

### 12/10/2026 — Arte do capítulo 4 no Meshy (realista, com peças móveis; aprovado pelo Allan)

- **Porta K-49** (Auto Split): porta de anteparo de aço num bloco de concreto.
  - A folha gira nas dobradiças quando a Hellem corta as soldas.
  - O bloco ganhou um vão aberto por trás (nova opção `holes` do `dev/articulate`), e a parede oeste do Arquivo tem uma abertura a partir do cap. 4: a porta aberta mostra o poço do cabo K.
- **Galeria K:**
  - **banco de baterias das células K**, com a lâmpada de estado que pisca ao carregar;
  - **repetidor** do robô, com o LED que o código pisca;
  - **grade do metrô** na ponta leste;
  - **entulho do desabamento**.
- **Laboratório 49/K:**
  - **projetor de slides** com o carrossel que gira um slide por vez (Auto Split, eixo vertical: nova chave `axis`);
  - **fita-mestra** em carretel na mesa;
  - **disjuntor** na parede leste ("LabBreaker", com a alavanca "Handle", para o cap. 5);
  - o texto da tela do segundo RK-7 agora fica sobre o vidro medido da tela.
  - O console é o mesmo modelo do rádio, de propósito: é o "segundo RK-7" da história.
- QA visual do túnel (cap. 4) e das estações zerada.
- **Créditos:** 346 (8 conceitos, 8 modelos e 4 cortes). O Allan aprovou "tudo (~330)"; o disjuntor, pedido depois pela sessão do cap. 5, passou 16 do previsto.

### 12/10/2026 — Fase 4: Capítulo 4 "Fora de Alcance" (só código, sem créditos)

Design em `docs/CHAPTER_04.md`. Pedido do Allan: "faça o próximo capítulo dessa forma". A arte do Meshy (console do laboratório, repetidor, células K, projetor, fita, grade, entulho) fica com a outra sessão; a lista de objetos, nomes e posições foi enviada a ela.
- **Simulação:**
  - `KNetwork` (nova): a galeria K como grafo (árvore) de túneis retos; sinal pela distância ao longo dos túneis (alcance 90 m) e −0,12 por curva; corrente de repetidores (cada um repassa no máximo o que recebe; liga com ≥ 0,25);
  - posição do robô na simulação (`robot.at`, enviada pelo console a cada 0,5 m), zona K com gasto 1,6×, 3 repetidores (`robot.drop_repeater` / `robot.pick_repeater`), eventos por nó (desabamento, galeria oeste, grade do metrô, laboratório);
  - células K (recarga que antecipa o Eco para 04:06), vídeo do laboratório (precisa de sinal ≥ 0,38 por 90 s; com o deck ligado, grava), fita-mestra (o robô traz e toca no deck);
  - Hellem: cortar a porta K-49 (ganha a cicatriz), descer a antena (base passa a 0,95 no pé da rampa), ouvir a verdade (+10, uma vez); ao ouvir o vídeo, confiança ≥ 60 → fica e confessa (H1), abaixo → vai embora;
  - calibração medida: sem a antena o melhor arranjo dá 0,36 no laboratório (dirige, não transmite); com a antena e repetidores nas curvas (N3, N6, N7) dá 0,50; uma ida e volta cuidadosa chega com < 20% de bateria.
- **Estação:** galeria construída a partir do mesmo grafo (`LineKSet`): rampa na parede sul da Sala K, células de junção, cabo K com etiquetas, trecho alagado (o robô fica lento), células K, desabamento, grade do metrô (com o grupo do Teo se ele chegou lá no cap. 3) e o laboratório (segundo console RK-7, slides do projetor, fita-mestra). Console do robô: mapa da galeria no canto da tela (planta tracejada, explorado em linha cheia, repetidores e alcance), tecla G para repetidor, recuo automático sem sinal. Porta K-49 com faíscas e folha abrindo; cicatriz no rosto da Hellem; ela sai pela porta blindada se for embora.
- **Testes:** 191 passando (22 de cenário e 6 de integração do capítulo 4).

### 12/10/2026 — Arte do capítulo 3 no Meshy (realista, com peças móveis)

- **Regra nova do Allan:** todo objeto novo é gerado no **modo realista** (`latest`), nunca no `meshy-t2` ("massinha de modelar"), e já pensado para as peças que vão se mexer. Registrada no `CLAUDE.md` e no `ART_BIBLE.md`.
- **Bonde 12** (Meshy, Auto Split): substitui o bonde de caixas na Rua Aurora.
  - As duas folhas da porta da frente são articuladas: abrem aos poucos enquanto o grupo força a porta, ficam abertas depois que ele passa, e no quadro R2 aparecem entreabertas.
  - O pantógrafo encosta no fio (o fio baixou para 4,42 m) e o arco sai da cabeça dele.
  - A tinta carboniza quando o bonde queima.
  - As janelas brilham quando a linha está ligada, há faróis e o número 12.
- **Entrada da Estação Aurora** (Meshy): escada descendo de verdade, sob um toldo curvo; a rua tem um vão sobre o poço da escada. A grade de incêndio desce da caixa do toldo, e o grupo desce os degraus em vez de andar no ar.
- **Arquivo de aço** (Meshy, Auto Split): a gaveta de baixo, amassada, dá um tranco e desliza para fora com a bandeja de anotações quando a Hellem a força (G214).
- **QA visual da Rua Aurora zerada:** carros paralelos ao meio-fio, barris longe do caixote, trilhos terminando antes do poço, recortes do chão sem faces coincidentes. A Rua Aurora e a estação do cap. 3 entraram no teste automático `test_world_qa`. **185 testes passando.**
- **`dev/articulate`:** novos filtros `zmax(v)` / `zmin(v)` (só um lado do modelo) e junta `slide_z` (gaveta).
- **`meshy.py`:** a criação de tarefas usa uma trava (`assets_src/meshy/.create.lock`). Três conceitos pedidos em paralelo leram o mesmo saldo e furaram a reserva da conta 1 (ficou com 32).
- **Créditos:** 146 neste bloco (4 conceitos, 3 modelos e 2 cortes).

### 12/10/2026 — Fase 4: Capítulo 3 "A Cidade Impossível" (só código, sem créditos)

Design em `docs/CHAPTER_03.md`. Pedido do Allan: "faça o próximo capítulo, só o código; geração não". A arte do Meshy (bonde, entrada do metrô, arquivo de aço) está com a outra sessão.
- **Simulação** (`scripts/sim/`, dados em `data/missions/m03/`):
  - `Timeline` (nova): clipes em duas cordas (ESTA NOITE / NÃO CABE NESTA NOITE), ligações de causa → efeito, conferência que custa 2 min e só diz "fecha" ou "N peças fora do lugar", deduções T1–T3;
  - o grupo do Teo é um segundo "andarilho" (`Simulation.group`, rotas em `routes.json` → `group_routes`) com persuasão própria (`group_persuasion`): aurora (pelo bonde), viaduto (pátio + viaduto), ficar, esperar, sair agora;
  - `feed_frame("cam04")`: a CAM-04 alterna a rua de agora (R1) e quadros da outra versão (R5, R3, R2, R4) a cada 24 s de jogo; para de alternar quando a noite diverge ou quando o incêndio acontece de verdade;
  - o rádio informa à simulação em que estação está travado (`radio.tune`): o Teo só é ouvido em 151,10;
  - SE-07 religa sozinha às 02:44; relés SE-07/SE-03/portão do pátio nos comandos de campo; a gaveta do turno 214 (G214) via tarefa da Hellem; cinco desfechos (aurora, viaduto, ficaram, incêndio, perdidos).
- **Estação:**
  - CAM-04 no banco de câmeras (tela da esquerda, no lugar da CAM-01; lista de câmeras por capítulo em `mission.json` → `cameras`), carimbo próprio nos quadros da outra versão e rasgo de imagem quando pula;
  - cenário `AuroraStreet`: bonde 12 em greybox (inteiro, aceso, arco, em chamas, queimado), barricada, fio aéreo, grade do metrô, grupo do Teo (modelo do operador) e a outra Hellem;
  - parede da linha do tempo (Sala de Rádio, parede sul, à direita da porta) com cópias impressas dos quadros, renderizadas de uma cópia privada da rua;
  - arquivo de aço no Arquivo (planta da tração; gaveta forçada com 213 anotações assinadas pelo jogador);
  - rádio: chamada do Teo, menu de plano com argumento, "esperem/saiam agora", "como está a rua?";
  - Hellem: "procurar a planta" (vai ao arquivo de aço com lanterna) e "olhar a CAM-04" (vai ao banco de câmeras);
  - a porta K-49 e a estante já aparecem abertas a partir do cap. 3; cartão de frequências ganha "TEO 151,10" se ele foi ouvido no cap. 2;
  - menu (Capítulo 3), cartela final, dicas de objetivo (`data/hints/m03.json`) e página 8 do manual (linha do tempo).
- **Cap. 2:** etiqueta "CICLO 4/7" no rack da Sala K (pendência da história).
- **Testes:** 163 passando (26 de cenário e 7 de integração do capítulo 3).
- **Capturas:** ainda não; a janela do teste do Allan estava aberta e a captura não desenha por baixo dela.

### 12/10/2026 — Objetos com peças móveis refeitos com o Meshy T2 (peças nativas)

- **Descoberta:** o modelo **Smart Topology (`meshy-t2`)** do Meshy gera o objeto já em peças soltas e texturizadas ("native part segmentation"; só uma linha da documentação fala nisso). É melhor que o Auto Split (que perde a textura e corta buracos) e que o Tripo (conta nova, textura não documentada). Custa 15 créditos por modelo; limite de 15 mil triângulos.
- **Refeitos com T2 (aprovado pelo Allan, 90 créditos):** painel de energia, console do robô, rádio, porta blindada, banco de câmeras e porta do elevador (CAM-03), a partir das mesmas imagens de conceito. Saíram mais limpos que os anteriores: painéis planos, quinas definidas e nada de "amassado". Escala ajustada para o tamanho de antes (painel ×1,2; rádio ×0,923), e cada modelo foi deslocado para o fundo continuar na parede.
- **`dev/articulate` sem Auto Split:** uma entrada sem `"split"` escolhe cada peça móvel como as peças soltas dentro de `box` (vista frontal, metros do modelo) e à frente de `min_z`, nunca o corpo. Sem cortes, não há buracos para tapar. As chaves, a alavanca do disjuntor, as alavancas do robô, o volante, o joystick, a sintonia e a folha da porta vêm do próprio modelo.
- **`dev/fit_overlays`, tipo `glass`:** o vidro da tela é a peça solta mais próxima da semente, com o tamanho do `hint`. É usado nas telas do rádio, do banco de câmeras e do robô, porque o vidro plano do T2 não tem a curvatura que o método por profundidade segue. Todos os mostradores, lâmpadas e telas foram reencaixados (folga p95 de 0,8–2,4 mm; o mostrador "sinal" do robô fica a 10 mm, entre os botões).
- **Porta do elevador:** a folha direita desliza por trás da esquerda (as folhas agora são peças separadas).
- **Ferramentas novas:** `dev/islands_view.tscn` (cada peça solta numa cor, só o corpo com `--body`, textura com `--textured`), `dev/probe_height.tscn` (altura da superfície de um modelo em pontos x,z) e `dev/probe_bounds.gd` (caixa de modelos brutos com escala).
- **QA:** o vestíbulo atrás da porta blindada é estrutura (`qa_float_ok`); a prancheta das anotações de turno avançou 4 cm na bancada do novo rádio. **130 testes passando.**

### 12/10/2026 — Sem "amassado", sem ruído, equipamentos variados, mais Hellem

- **Itens "enrugados" (pedido do Allan):** a textura de cor dos modelos do Meshy está limpa; o defeito é a malha. O Meshy reduz os consoles a triângulos longos e finos e dá uma normal suave a cada ponto, aí cada triângulo arrasta a inclinação de um chanfro pelo painel plano e aparece um vinco.
  - Correção na importação (`MeshFixes.smooth_crumples`, chave `"smooth": [voltas, ângulo]` em `data/asset_fixes.json`): filtro bilateral das normais das faces e normais por canto com corte por ângulo (30°; 40° nas peças redondas). Posições e UV não mudam, então os encaixes medidos continuam valendo.
  - Medido com `dev/mesh_quality.gd` (índice de "amassado", em graus): consoles de 9–18 para 0,7–3,4; portões e postes de 22–32 para 0,5–9. Personagens ficam de fora.
  - Todos os 28 modelos do Meshy reimportados e os 6 articulados regerados.
- **Ruído (pedido do Allan: "conserte qualquer ruído"):** nova ferramenta `dev/noise_audit.tscn` + `tools/noise_report.py`. Ela tira quadros seguidos de 8 vistas paradas ou girando devagar e mede o que muda entre quadros, com mapa de calor.
  - O granulado de filme do pós-processamento era quase todo o ruído: com a imagem parada, 15–41% dos pixels tremiam. Ele foi tirado.
  - TAA ligado e FXAA desligado: o "chiado" de detalhes finos com a câmera girando cai 2,5×. O TAA amolece a imagem, então o pós ganhou um realce adaptativo (CAS) em meia força.
  - Resultado: com a imagem parada, menos de 0,5% dos pixels mudam (variação média de 0,13 a 0,39 em 255; antes, 2,2 a 2,9). Girando a câmera, o "chiado" caiu de 2,6–3,6 para 0,4–1,0. Opção nova em Vídeo: "Suavizar serrilhado em movimento (TAA)".
  - **Sombras serrilhadas:** `dev/probe_shadow_light.tscn` desliga a sombra de cada luz por vez e diz qual desenha um pedaço da imagem. A culpada era a luminária pendente (cone de 72°), que caía num bloco pequeno do atlas de sombras. Correção: atlas de 8192 na qualidade média e alta e de 4096 na baixa (antes, 4096 e 2048), com a luz mais próxima recebendo um quadrante inteiro (+150 MB de vídeo, sem custo medido). A sombra do corpo do jogador também some no modo foco, porque saía de onde ele estava parado.
  - **Atenção:** as configurações do Allan estão em qualidade **Baixa**. As capturas desta sessão usam essa qualidade.
- **Equipamentos variados (não só painéis):**
  - **Quadro de sinais → parede de papéis:** um quadro de cortiça de 2 × 1,15 m na parede da sala do rádio, com luminária de garra.
    - Cada sinal vira uma ficha alfinetada.
    - Cada conflito vira uma nota amarela, com barbante vermelho e azul até as fichas que discordam e o carimbo "ANALISAR".
    - O dossiê datilografado do sinal escolhido fica à direita.
    - Papel não precisa de energia.
    - De longe, o quadro vira uma textura com mipmaps, para não cintilar.
  - **Mapa → mapa de papel sobre uma mesa de aço** (CC0), com dobras, as rotas em lápis de cera vermelho e um alfinete na última posição informada da Hellem. Na mesa ficam ainda luminária, régua, lápis e caneca.
  - **Sensores → registrador gráfico de papel** (Meshy: conceito + modelo com malha em quadrados, 39 créditos):
    - fica numa prateleira de parede;
    - a caneta vermelha desenha a vibração do pilar P2 e a azul a passarela, com a linha de limite e carimbos impressos;
    - uma luz interna ilumina o papel;
    - os mostradores do modelo ganharam ponteiros vivos;
    - uma plaqueta "RK-7 · REGISTRADOR R3" cobre a marca impressa no modelo;
    - o gráfico já impresso desce da prateleira até o chão.
  - `MeshFixes.drop_islands` (chave `"drop_islands"`) apaga os fragmentos soltos que o Meshy faz de partes finas, como o rolo de papel.
- **Hellem: mais 10 animações** (Meshy, 30 créditos):
  - lanterna procurando no arquivo;
  - dor de cabeça com o ar ruim;
  - beber água em pé e sentada (com uma caneca na mão);
  - responder sentada;
  - ouvir o operador quando ele chega perto e olha para ela;
  - ficar atordoada no Eco;
  - acenar para a CAM-03 pedindo ajuda enquanto o elevador está sem energia;
  - desmaiar onde está quando o CO₂ passa do limite e levantar quando o ar limpa.
  - As animações sentadas têm alturas diferentes, então IK nas pernas planta os pés no chão.
- **Mãos no console:** os braços somem quando não há nada para segurar ou tocar, e a parte do ombro foi cortada (não tapa mais a mesa).
- **Testes:** suavização (vinco some, quina fica), fragmentos, parede de papéis, mapa de papel, Hellem desmaiando e levantando. **130 passando.**
- **Proposta para aprovação do Allan (não feita):** refazer no Meshy, com malha em quadrados (`topology quad`), os consoles mais vistos. O registrador mostrou que assim fica bem mais limpo. Seriam ~35 créditos cada, ~140 para rádio, câmeras, energia e robô.

### 12/10/2026 — Mãos no console, robô por elevador, Hellem viva na estação, história fechada

- **Hellem e o operador** (commit `e0f16b5`):
  - a Mara virou **Hellem** em textos, legendas, nós e testes;
  - o jogador escolhe o nome do operador no menu ("Quem está no turno esta noite?"); ele aparece nas falas, na assinatura das anotações de turno, na fita K e na transmissão do Eco;
  - corpo do operador gerado no Meshy (conceito, modelo, rig e 10 clipes): pés e pernas aparecem ao olhar para baixo, gira no lugar, braços relaxados;
  - 10 clipes extras da Hellem; alavancas do console do robô, porta do elevador e joystick do banco de câmeras articulados;
  - **bíblia da história** em `docs/HISTORIA.md` (objetivo "Antes do sétimo Eco", Projeto ENSAIO 49/K, reviravoltas dos capítulos 3–5, quatro finais e ganchos para outro jogo). Substitui `CAMPANHA.md`.
- **Mãos do operador nos consoles** (`scripts/station/console_arms.gd`):
  - uma cópia do operador só com os braços (mangas, antebraços e luvas) fica sob a câmera do foco; IK de dois ossos (`TwoBoneIK3D`) leva cada mão ao alvo e um modificador vira a mão (palma para baixo, dedos para o alvo);
  - **robô:** as duas mãos seguram as alavancas e acompanham o movimento delas ao dirigir; o corpo se inclina para a frente quando o braço não alcança;
  - **telas:** um clique leva o indicador da mão direita ao ponto clicado;
  - **rádio:** girar a sintonia leva a mão ao botão; **energia:** a mão esquerda vai ao interruptor que mudou e à alavanca do disjuntor; **câmeras:** a mão esquerda vai ao joystick, que inclina para a frente ao aproximar uma imagem;
  - o console diz onde as mãos vão (`Console.hand_targets`, `reach`, `grip_point`); sem alvo, as mãos ficam fora de vista.
- **Um robô só:** ele mora na doca da oficina, sobre um elevador. Ao assumir o controle, o elevador desce 4 m pelo poço até o túnel (o túnel agora fica embaixo da estação, no mesmo mundo); a câmera do robô mostra a descida, e ele sobe sozinho quando volta. Um giroflex âmbar no poço gira enquanto o elevador se move.
- **Hellem no capítulo 2** (clipes extras do Meshy):
  - sem tarefa, ela senta na cadeira dela junto à mesa do mapa (levanta antes de sair para uma tarefa); com sono (CO₂ alto), cochila sentada;
  - no painel, fala pelo rádio da jaqueta quando responde no interfone; perto do jogador, fala gesticulando;
  - no arquivo, agacha para olhar o cabo K; no Eco, fica em alerta;
  - cada clipe do Meshy tem um deslocamento próprio do quadril; o modelo desliza junto com a transição para nada pular.
- **Porta do elevador da CAM-03:** a folha desliza e mostra a cabine escura quando a Hellem espera e a estação liga o elevador. A ferramenta `dev/articulate` ganhou `box(x0,y0,x1,y1)` e `"split_parts": "all"` para recortar uma peça por região quando o corte do Meshy junta a folha com o batente.
- **Testes:** robô e túnel em coordenadas do túnel; Hellem senta, levanta e gesticula; mãos nos consoles. **124 passando.**

### 12/10/2026 — Objetos sem rig animados (Meshy Auto Split + dev/articulate) e segunda conta do Meshy

- **Pesquisa de articulação:** ATOP, Articulate-Anymesh, PartField, FreeArt3D, URDF-Anything e Kinematify exigem NVIDIA/CUDA (o Mac M4 não tem). Por isso, aprovado pelo Allan: **Meshy Auto Split** (`meshy.py create auto-split`, 10 créditos cada) no painel de energia, na porta blindada e no rádio. Gasto: 30 créditos (conta 1).
- **`dev/articulate.tscn`** (regras em `data/articulation.json`):
  1. o corte do Meshy perde a textura, então a ferramenta usa o corte só para saber de que peça é cada triângulo do modelo original texturizado;
  2. recorta a peça móvel (só o cabo da alavanca; só a alavanca do interruptor, sem a base);
  3. acha o eixo (base da alavanca, eixo da roda, eixo medido do botão de sintonia);
  4. grava `assets/models/articulated/*.scn` com um "pivot" por peça;
  5. `Console.joint` / `drive_joint` animam as peças no jogo.
- **No jogo:**
  - os 10 interruptores do painel sobem e descem com as cargas;
  - a alavanca do disjuntor cai com um estalo quando ele desarma e volta quando é rearmado;
  - o botão de sintonia do rádio gira com a frequência (3 voltas na faixa);
  - a roda da porta blindada dá 2 voltas antes de a porta abrir.
- **Segunda conta do Meshy** (`MESHY_API_KEY_2`, 1130 créditos): o `meshy.py` usa a conta 1 até não cobrir a tarefa e então a conta 2. `balance` mostra as duas.
- Teste novo em `test_station_animation.gd`. **121 passando.**

### 12/10/2026 — Telas encaixadas no vidro com a mesma ferramenta; ATOP avaliado

- **Telas** (10 ao todo: rádio ×2, câmeras ×3, quadro de sinais, mapa, sensores, robô e o monitor CRT CC0 usado em 4 consoles): a ferramenta acha o vidro pela **profundidade**, não pela cor (cada vidro tem uma cor e alguns têm texto impresso).
  - Parte de um plano tangente no centro do vidro e cresce enquanto a altura cai; nunca sobe acima do ponto mais baixo já alcançado.
  - Mede o contorno, a curvatura (malha 33×25 que segue o vidro abaulado, até 4 cm) e o raio dos cantos.
  - No jogo, `Console.add_fitted_screen` cria a tela curva; o clique cai onde a imagem está.
  - Todas com folga p95 de 0,8–2,3 mm.
- **ATOP** (pedido do Allan para animar objetos sem rig; https://github.com/aditya-vora/atop):
  - exige GPU NVIDIA com CUDA, e este Mac M4 não tem;
  - a etapa que gera o objeto 3D articulado ainda não foi publicada ("Coming soon"): hoje só saem vídeos;
  - precisa do modelo já separado em partes, e os modelos do Meshy são uma peça só.
  - Alternativa proposta: separar a parte móvel no Godot (região + eixo medidos pela ferramenta) e animar por código.

### 12/10/2026 — Ferramenta de encaixe preciso das peças vivas (pedido do Allan: "tem que ficar bem coladinho")

- **Ferramenta** `dev/fit_overlays.tscn`. Roda em cerca de 1,5 min, com uma janelinha sempre por cima, e mede cada peça de `data/console_overlays.json`. Para cada máquina, ela:
  1. renderiza a máquina de frente, sem luz, a 2048 px;
  2. acha a peça pintada pela cor (face marfim, lâmpada âmbar, anel da sintonia), atravessando os riscos finos da escala;
  3. lança raios na malha real e ajusta o plano da face (mínimos quadrados centrado, em 64 bits; em 32 bits ficava 5 mm fora);
  4. mede o contorno verdadeiro nesse plano, incluindo a inclinação (os VU do rádio têm 22°);
  5. grava um mapa de relevo 33×25 só com pontos da face (moldura e botões não contam);
  6. confere a folga entre os pontos medidos.
  - Saída: `data/console_fits.json` e `dev/out/fit_<modelo>.png`, com os contornos encontrados.
- **No jogo** (`Console.add_fitted_gauge`, `add_fitted_lamp`, `fit_transform`):
  - a face do mostrador é uma malha que acompanha o relevo da face real, a 0,8 mm acima, e 3% maior para entrar sob a moldura;
  - a lâmpada é uma calota do tamanho da cúpula pintada;
  - o ponteiro da sintonia corre sobre o anel;
  - no painel de sensores, onde o ponteiro antigo é modelado, a face fica lisa logo acima dele.
- **Resultado:** 32 peças com folga de 0,8–0,9 mm (p95) e nada atravessando. As exceções são os dois mostradores grandes dos sensores: 9 mm acima da face, para cobrir o ponteiro modelado, mas ainda dentro da moldura cromada.
- Teste `tests/data/test_console_fits.gd`: toda peça tem medida, com tamanho coerente e encontrada onde foi procurada.
- **Quando trocar um modelo de console:** rode a ferramenta de novo e confira o PNG.

### 12/10/2026 — O que se usa, se mexe (animação por código, sem créditos)

- **Mostradores vivos** (`scripts/station/gauge.gd`): um mostrador com luz de fundo e ponteiro com mola (passa um pouco do ponto e assenta) sobre os mostradores pintados dos modelos.
  - Rádio: 4 VU (sinal, áudio, transmissor, alimentação) e ponteiro da sintonia.
  - Sensores: VS-N1, SG-N2 e alimentação.
  - Painel de Energia: 6 mostradores (volts, corrente do gerador, quadro, frequência, alimentadores A e B) e uma lâmpada por carga em cima de cada chave.
  - Robô: sinal e bateria.
  - Banco de câmeras: um por imagem e dois na mesa.
  - Tudo cai e apaga sem energia.
- **Gerador** treme no suporte conforme a carga; parado quando desligado.
- **Luminárias pendentes** balançam na corrente depois de um tranco (disjuntor desarmando, Eco, porta blindada); a luz e as sombras balançam junto.
- **Robô na doca** gira a cabeça devagar.
- **Prancheta:** é levantada antes de ler e colocada de volta depois.
- **Meshy:** o Animation API só anima personagens com esqueleto (humanoide ou quadrúpede). Pela documentação, "Props, buildings, and vehicles cannot be rigged". Proposta ao Allan: 10 ações para a Mara num pedido só (30 créditos), aguardando aprovação.
- Proposta de história, inimigo, capítulos 3–5 e finais em `docs/CAMPANHA.md` (aguardando o Allan).
- Testes: `test_station_animation.gd`. **119 passando.**

### 12/10/2026 — Texturas piscando nas faixas listradas (z-fighting)

- **Relato do Allan, com print da janela:** as faixas amarelas dos batentes "bugam como um bloco dentro do outro".
- **Causa:** a face do batente listrado ficava no mesmo plano do fim da parede e da faixa pintada. A verga também coincidia com a parede de cima. As duas texturas disputavam o pixel.
- **Correção:**
  - batentes 12 mm para dentro do vão;
  - verga 12 mm abaixo e 4 mm mais grossa;
  - fundo dos prédios das câmeras afastado das laterais;
  - cantos da Sala K sobrepostos.
- **A inspeção (`WorldQa`) ganhou a checagem ZFIGHT:** caixas de materiais diferentes com faces no mesmo plano, voltadas para o mesmo lado e visíveis. Ignora faces escondidas (no chão, contra outra peça, viradas para fora do mundo). **0 casos em todos os mundos**, e isso faz parte do teste `test_world_qa.gd`.
- Captura de uma janela específica do jogo (para ver o que o Allan vê): `screencapture -x -o -l <id> arquivo.png`; o id sai de um script Swift com `CGWindowListCopyWindowInfo` (dono "Godot", título "DEAD AIR (DEBUG)").

### 12/10/2026 — O jogo se explica sozinho, e há um manual em forma de livro

**Pedido do Allan:** primeiro, "eu mesmo não sei jogar". Depois ele refinou: "não quero instruções aparecendo na tela o tempo todo; quero que seja autoexplicativo e, se quiser, um manual, um livro na tela inicial, sem vazar todas as informações".

- **Saiu** o passo a passo com painel, seta e relógio parado, e saíram as dicas que pulavam na tela (foi construído e removido no mesmo dia).
- **Manual da Estação** (`scripts/ui/station_manual.gd`): um livro de papel com 8 páginas (controles, receptor, câmeras, quadro de sinais, energia, robô, arquivo, interfone e alimentadores). Abre pela tela inicial e pelo menu de pausa; ← → viram as páginas. Explica o equipamento, **nunca a história nem as soluções**.
- **A estação se explica:**
  - cartão de frequências colado na parede ao lado do rádio (152,40 Defesa Civil · 147,30 Resgate);
  - legenda SINTONIA junto aos botões do rádio;
  - lâmpada âmbar e bipe quando alguém chama;
  - as anotações de turno na mesa do rádio;
  - a própria Mara pelo rádio.
- **Único lembrete na tela:** "[Q] sair", bem apagado, embaixo, só enquanto se usa um console.
- **"Mostrar objetivo atual (ajuda)":** opção nas Configurações, **desligada por padrão** (`scripts/station/objective_hint.gd`, regras em `data/hints/<missão>.json`).
- Rolagem das listas nas telas funciona com o trackpad do MacBook e com a Magic Mouse (antes o gesto de dois dedos não chegava às telas).
- Segurar T (esperar) funciona em qualquer console.
- Testes: `test_station_help.gd` e `test_screen_scroll.gd`. **115 passando.**
- Dev: `--manual=N` abre o livro na página N.

### 12/10/2026 — Revisão objeto por objeto (pedido do Allan: "ver se nada flutua ou entra em outro")

- **Inspeção automática** (`dev/world_qa.gd`, `WorldQa`): monta cada mundo (as três câmeras, o túnel do robô nos dois capítulos e a estação nos dois capítulos), dá colisão exata a cada malha e verifica, objeto por objeto:
  - **flutuando:** nada embaixo (até 4 cm) e nada ao lado ou em cima que o segure;
  - **apoiado só de um lado;**
  - **atravessando outro objeto.**
  - Rodar à mão: `$GODOT --headless --path . res://dev/qa_world.tscn -- --target=bridge|yard|metro|tunnel|station [--mission=m02] --nomerge`.
  - Virou teste (`tests/integration/test_world_qa.gd`): **0 problemas em 7 mundos**.
- **CAM-01 (ponte):** as margens e o canal agora vão de ponta a ponta (antes eram dois blocos soltos no vazio), com céu noturno em vez de preto. O vão da ponte chega até o cais. Os postes estavam metade fora da pista e atravessando o guarda-corpo. O muro do cais fazia um degrau na entrada da ponte. A cidade continua pelos lados e ao fundo, em três fileiras.
- **CAM-02 (pátio):** chão amplo, trilhos assentados sobre os dormentes (estavam enterrados 7 cm), passarela com rampas, pilares e guarda-corpo (antes era uma laje solta no ar), cerca que não atravessa o portão e poste fora do vagão tombado.
- **CAM-03 (metrô):** o poço do elevador virou um bloco inteiro sob o prédio, a porta ficou rente à parede e a luz de chamada saiu do ar.
- **Túnel e Sala K:**
  - cano com apoios de concreto, passando pela válvula;
  - fundo do canal sob os pilares vistos pela janela de inspeção;
  - luminária presa ao teto (estava 75 cm abaixo);
  - baterias que não atravessam a parede e cabo pelo chão.
- **Estação:**
  - compressor dentro da sala de energia (o modelo tem a origem a 4 m da peça; `Kit.place(..., centered)`);
  - caixa de ferramentas e morsa sobre o carrinho (flutuavam 7 cm);
  - monitores CRT afastados das paredes (o fundo do tubo atravessava a parede);
  - caixote do corredor fora do caminho da Mara;
  - lixeira, galão, câmera de segurança e prancheta ajustados;
  - duto com tirantes e apoio até o teto;
  - abraçadeiras dos canos agora em anel.

### 12/10/2026 — Fase 4: Capítulo 2 "Energia Fantasma"

Design em `docs/CHAPTER_02.md` (inclui a tabela "onde fica cada coisa").
- **Simulação** (`scripts/sim/`, dados em `data/missions/m02/`):
  - alimentadores A e B, carga fantasma em K (1→4 U às 01:30, 02:20, 03:10, 03:50), histórico de carga a cada 30 s;
  - religador do B: desligado à mão, religa em 6 s; só fica aberto com a Mara segurando;
  - tarefas da Mara pelo interfone (segurar/religar B, rearmar disjuntor, ler o amperímetro, seguir o cabo K); uma por vez; recusa com confiança < 30;
  - CO₂: ventilação desligada → sonolenta aos 15 min (tarefas no dobro do tempo), dormindo aos 25 min;
  - Teo em 151,10 às 02:00, 02:40 e 03:20, contado só se o jogador estiver sintonizado;
  - armadilha do gerador (confiança −15), desfechos corte / isolado / ignorado, herança do capítulo 1 (`user://campaign.json`).
- **Estação:**
  - menu com escolha de capítulo e cartela de abertura ("CAPÍTULO 2 · ENERGIA FANTASMA · Dia 4 · 01:28");
  - registrador de carga novo na Sala de Rádio (três penas, pulsos de 40 s);
  - painel de energia com amperímetro do gerador × soma do quadro, chaves A/B/gerador/S-49 e CO₂;
  - CAM-03 alimentada por K: imagem congelada que só pula nos pulsos, continua no ar com o B aberto, morre se K for cortado; carimbo do Dia 5;
  - rádio com a frequência do Teo, "portadora perto de 151 MHz" no log e o menu do interfone com o estado da Mara;
  - **Mara dentro da estação:** anda de verdade pelas portas até a tarefa, com passos e sombra; lanterna no Arquivo; fica na Energia segurando o B; cochila em pé com ar ruim;
  - cabo K pelo teto do corredor com etiqueta de latão (K4); porta soldada K-49 atrás da última estante do Arquivo, que desliza quando a porta é achada (K5);
  - **Sala K** no túnel do robô: duto com grade arrombada, rack com transmissor antigo, toca-fitas, baterias, cadeira virada para o rack, luz vermelha que pisca nos pulsos e fusível K;
  - fita da linha K no deck do Arquivo (K7) e cartela final do capítulo 2 com as transmissões do Teo.
- **CC0 novos (Poly Haven):** worn_metal_rack, vintage_radio_transceiver, caged_hanging_light, cassette_player.
- **Testes:** 108 passando (18 de cenário do capítulo 2 e 8 de integração na estação).

### 12/10/2026 — Revisão geral pedida pelo Allan (sem créditos)

**Pedido do Allan:**
- corpo de verdade com sombra e pés visíveis;
- nada de blocos genéricos;
- reflexos e sombras realistas;
- revisão de cada canto e cenário mais diverso;
- terminar o que faltava e começar a Fase 4.

O Allan **negou créditos agora**, então tudo veio de CC0 (Poly Haven, ambientCG) e de modelos do Meshy já pagos.

- **Corpo do jogador** (`scripts/station/player_body.gd`):
  - modelo com rig e animações parado, andar e correr misturadas pela velocidade;
  - as pernas viram na direção do passo lateral e andar para trás toca a animação ao contrário;
  - uma cópia invisível projeta a sombra completa;
  - a câmera fica no osso da cabeça.
  - **Provisório:** usa o modelo da Mara. O operador próprio (~70 créditos) fica para depois de 11/11. Trocar é só mudar `BODY_SCENE`.
- **CC0** (`tools/polyhaven.py`, com registro em `CREDITS.md`):
  - 39 modelos e 16 texturas, com piso, parede e faixa diferentes por sala;
  - Arquivo: estantes de aço com caixas e pastas, mesa com luminária acesa;
  - Rádio: cadeira, relógio, extintor, câmera de segurança;
  - Energia: blocos de concreto e faixa vermelha, compressor, barris, armários elétricos;
  - Oficina: carrinho, caixa de ferramentas, morsa e tampa do túnel no piso;
  - Corredor: duto de ventilação, caixotes e lixeira.
  - As telas que eram caixas viraram monitores CRT de verdade sobre armários e carrinhos. Os documentos viraram pranchetas.
- **Cidade:** asfalto, calçadas, trilhos enferrujados, fachadas de fábrica e de prédio, cerca de alambrado, barreiras de concreto, carros cobertos e postes.
- **Reflexos:** uma sonda de reflexo por sala (projeção em caixa) e SSR nos presets médio e alto.
- **Chegada da Mara em pessoa:** a porta blindada abre e ela entra pelo corredor (ou sobe pela tampa do túnel na oficina). A animação muda se ela estiver ferida.
- **Revisão sala por sala** (`dev/out/sweep.sh`, quatro direções por sala). Corrigido:
  - sombra preta do painel de sensores;
  - oficina escura;
  - duto atravessando a moldura da porta blindada (acusado pelo teste de recorte).


### 12/10/2026 — Fase 3: desempenho e trailer

- **Geometria estática** juntada por material e por célula de 6 m (`StationBuilder.merge_static`), mais occluders nas paredes.
  - O corredor caiu de 1.006 para ~400 draw calls.
  - Comparação alternada na Sala de Rádio, em 1080p: 50–59 fps juntando contra 38–40 fps sem juntar; os picos (p99) caíram de 46–72 ms para 18–31 ms.
- **Trailer:** 7 tomadas gravadas com o Movie Maker (`dev/trailer.tscn`), primeiro corte de 63 s com som (`dev/out/trailer/dead_air_corte1.mp4`, fora do git).
- **Túnel:** neblina mais leve e farol mais forte. O feed do robô estava quase só ruído.

### 12/10/2026 — Fase 3: lotes A–D (arte final)

- **Créditos:** 569 nos lotes, mais 30 na nova tentativa da estante. Saldo: 222.
- **Estação:**
  - terminal do Quadro de Sinais, mesa de mapa e painel de sensores (modelos do Meshy com as telas encaixadas nas CRTs);
  - deck de fita v2 (o anterior estava borrado);
  - fone de ouvido na mesa do rádio.
  - A estante do Arquivo falhou duas vezes no Meshy: o remesh destrói as prateleiras ocas. Ela agora é montada no Godot (`StationBuilder.shelf_unit`).
- **Robô:** montado de três peças (chassi com esteiras, cabeça-câmera, braço).
  - A cabeça acompanha as curvas e o braço se mexe ao trabalhar.
  - O robô aparece na doca da oficina quando está em casa.
  - Válvula V-3 e caixa de junção do VS-N1 no túnel.
- **Mara:** modelo com rig e 6 animações (parada, andando, andando e olhando em volta, ferida, respirando assustada, abrindo porta).
  - Aparece nas câmeras e na fita da CAM-02, que também mostra a "segunda figura", uma cópia dela.
- **Cidade:** cabine de pedágio, cancela da pista, portão da passarela, postes (a luz vem da cabeça do poste), vagão tombado, portão do pátio e porta do elevador.
- **Interface e áudio:**
  - menu principal com fundo 3D (o console no escuro, câmera à deriva);
  - configurações em abas, com qualidade gráfica, escala de render e remapeamento de teclas;
  - sons procedurais novos: gotas, ventilação (some quando a ventilação é desligada) e o som do Eco.
- **Ferramentas:**
  - `tools/reimport_fixes.sh` (reimporta depois de editar `asset_fixes.json`);
  - `dev/city_view.tscn` (vê um set da cidade sem o filtro de câmera);
  - a captura de modelos agora enquadra personagens pelo esqueleto.
- **Câmeras da cidade com iluminador infravermelho**, como as de verdade:
  - um spot junto da lente;
  - uma camada `ir_reflect.gdshader` que faz faixas refletivas e pele brilharem.
  - A Mara agora fica legível no feed noturno.
- **Bugs achados nas capturas e corrigidos:**
  - a Mara atravessava o vagão tombado e ficava invisível no feed;
  - a cabeça do poste fazia sombra na própria lâmpada e apagava a pista;
  - a cabine de pedágio tapava a CAM-01;
  - os prédios do outro lado do canal flutuavam;
  - a tela do painel de sensores ficava afundada.
- **Testes:** 80 passando.

### 12/10/2026 — Iteração 3: luminárias, recortes, passarela, fita da CAM-02

- **Luminárias do Meshy:** pendente, arandela, emergência e fluorescente (72 créditos, `assets/models/props/lamp_*.glb`). Ficam em `StationBuilder.bulb/wall_lamp/emergency/tube_light`.
- **Revisão de recortes:** `Station.qa_overlaps()` e `tests/integration/test_station_qa.gd`. Os 24 recortes encontrados foram corrigidos.
- **Presets ajustados** pela medição. Números na seção de desempenho.
- **Design:** a passarela exige uma prova de hoje (S04, S10 ou S12). Fita CAM-02 com S15 (a segunda figura). Detalhes em `MISSION_01.md` §6.1.
- **Dev:** `--tape=cam02_d3`, `--scale=<f>`, `--quality=<preset>`.
- **Testes:** 79 passando.

### 12/10/2026 — Playtest 01 (autoteste) e iteração 2

- **Relatório:** `docs/PLAYTEST_01.md`, com as cinco perguntas respondidas, os números de ritmo antes e depois e as mudanças.
- **Design:**
  - Mara precisa duvidar da pista antes de aceitar outra rota (`radio.contest`). "Dois contra um" vale até o jogador mostrar a dependência do boletim ou a câmera congelada.
  - "ANALISAR" nos conflitos do Quadro gera as deduções I1 e I2.
  - Novo sinal S14 (quadro da rede).
  - Paciência às 03:25/03:35/03:45.
  - Mara fala durante a caminhada.
- **Ritmo:** o tempo corre 4× enquanto Mara caminha (`Sim.TRAVEL_SPEEDUP`), e há comandos de campo na Sala de Rádio (`FieldControl`, com as linhas de carga compartilhadas em `LoadRows`).
- **Avisos:** novo sinal, conflito e falta de energia (com a sala onde ligar), numa fila.
- **Visual:**
  - texturas PBR CC0 do ambientCG em `assets/textures/cc0/` (veja `CREDITS.md`), aplicadas em triplanar no espaço do mundo pelo `StationBuilder.surface()`;
  - colunas, vigas, molduras com faixa de perigo, tubulação, cabos, decals de umidade e poças;
  - arandelas no corredor e fluorescente na oficina;
  - PCSS, SDFGI no preset alto e presets de qualidade (`video/quality`, padrão médio);
  - tela do robô a 2 fps quando visível.
- **Testes:** 75 passando.

### 12/10/2026 — Fase 1 (protótipo em greybox)

**Simulação** (`scripts/sim/`, pura, testada headless)
- **Peças:**
  - `Simulation`: intenções, efeitos, desfechos, save/load e log de intenções para replay;
  - `MissionClock`, `Condition` (linguagem de condições em JSON) e `EventScheduler`;
  - `PowerGrid`: 12 U, disjuntor, pulsos, aquecimento, ventilação que religa e derruba carga;
  - `SignalGraph`: sinais, conflitos, dependências e apoio independente;
  - `MaraAgent`: rotas, espera em requisitos com fala, perigos, chegada;
  - `RobotModel` e `WorldState`.
- **Dados da Missão 1** em `data/missions/m01/` (fatos, energia, sinais, eventos, rotas e persuasão). Textos PT-BR/EN em `data/i18n/m01.csv` e `ui.csv`.

**Estação jogável** (`scenes/station/station.tscn`, montada por `scripts/station/station.gd`)
- **Salas:** Rádio, Arquivo, Energia e Oficina, ligadas por um corredor, mais a porta blindada.
- **Luz:** ligada à carga "lights" e pisca no Eco.
- **Jogador:** primeira pessoa, lanterna e **modo de foco** nos consoles (o mouse clica nas telas; no controle, um cursor virtual).
- **Consoles com telas CRT no mundo** (SubViewport + `crt_surface.gdshader`):
  - **Rádio:** sintonia (147,30 MHz Mara, 152,40 boletim), log, menu de resposta com rotas e argumentos por evidência, lâmpada de chamada, "aguardar" (T) e a voz de rádio procedural da Mara.
  - **Banco de câmeras:** 3 sets 3D greybox (`scripts/city/`) a 5/15 fps.
    - CAM-01 é o quadro congelado: postes acesos, seco, saco parado no ar.
    - CAM-02 mostra o pátio com chuva, o vagão e o portão acorrentado; Mara passa ao vivo na rota longa.
    - CAM-03 mostra a Linha Norte, o elevador e a **anomalia às 03:24**, com carimbo 03:58.
  - **Quadro de Sinais:** conflitos sem veredito, metadados, dependências e apoio independente.
  - **Sensores:** VS-N1 vira ruído com a bomba ligada; SG-N2 tem aquecimento.
  - **Mesa de mapa:** o mapa oficial desatualizado, rotas clicáveis com o que cada uma exige e a última posição relatada da Mara.
  - **Energia:** cargas, unidades, disjuntor (rearmar pela tela ou pela alavanca) e quadro da rede da cidade ("N2 sem energia desde D1 23:48").
  - **Deck de fita:** minijogo de *tracking* que recupera a fita da CAM-01 (o colapso de D1) e o rolo TX com a voz do operador.
  - **Robô:** túnel de serviço próprio, controle de tanque, latência com sinal fraco, bateria, farol, retorno automático, válvula V-3, junção do VS-N1 e janela de inspeção do pilar P2.
  - **Documentos:** livro de obras e anotações de turno; a leitura pausa o relógio.
- **Interface:** legendas ajustáveis, avisos na tela, menu de pausa com configurações, salvar/carregar (F5/F9 e autosave), tela de desfecho com a transmissão do Eco e menu principal.
- **Ritmo:** quando Mara chega em segurança, o tempo acelera até o Eco, para não sobrar espera morta.
- **Áudio:** 100% procedural (`AudioDirector`): relés, passos, zumbido do gerador acompanhando a carga, estática, voz de rádio, bipes, motor.

**Assets** (264 créditos, aprovados pelo Allan)
- Banco de câmeras, painel de energia (escala ×1,5 na importação), gerador, console do robô e porta blindada, todos aprovados.
- Deck de fita: **provisório**. A nova tentativa também saiu borrada; refazer na Fase 3 com conceito frontal 1:1.

**Plugins e fontes**
- GUT 9.6.1 e Dialogue Manager 3.10.4 (instalado; o spike foi adiado, ver "Decisões").
- Fontes OFL: VT323, IBM Plex Mono/Sans e Barlow Condensed.

**Revisão de código independente** (subagente). Achados corrigidos, todos com teste:
- Mara aceita outra rota enquanto ainda espera no início de uma (portão trancado, escada alagada), e a paciência das 03:40/03:50 continua valendo nesse caso. Antes, um clique errado deixava só a armadilha ou o silêncio.
- O botão "Aguardar" do rádio fica sincronizado. O rádio mostra o relógio e o indicador ▶▶.
- Avisar sobre o viaduto no meio do pátio não dá mais tempo grátis (conta do passo).
- A fala "abre o portão" tocava duas vezes.
- **Disjuntor:** 30 s de apagão antes de poder rearmar, como manda o design.
- **Painel de energia:** os botões não são mais reconstruídos (antes, cliques se perdiam).
- **Save:** inclui o robô (posição, trilha e farol) e o rádio (frequência e log).
- **Ritmo:** a aceleração até o Eco é calculada a partir do estado, então também funciona depois de carregar.
- **Anomalia da CAM-03:** o relé R5 registra o evento e ela pode ser vista depois pelo "LOG R5" no Quadro.
- **Legendas:** só mostram o que o rádio captou.
- **Campanha:** a energia gasta entra nos resultados.
- **Menu:** a simulação para de rodar ao voltar para ele.
- **Bug visual achado na checagem:** o topo da tela de energia ficava dentro da caixa.

**Testes:** 68 GUT, todos passando.
- **Unidade:** relógio, condições, energia, sinais, robô.
- **Dados:** referências, chaves de tradução, operadores.
- **Cenários:** todas as rotas, armadilha, falta de tempo, persuasão, save/load, replay.
- **Integração:** botões reais da estação.

**Desempenho depois da passada visual** (12/10, MacBook Air M4, com o jogo do Allan fechado)

| Preset | Recursos |
|---|---|
| Alto | SDFGI, SSIL, SSAO alto, PCSS, neblina 64³ |
| Médio (padrão) | SSAO baixo em meia resolução, neblina 48³ |
| Baixo | SSAO muito baixo, neblina 32³ sem filtro, sem sombras nas luzes fracas |

- **Escala de render equivalente a 1080p**, dentro de uma janela de 3840×1664:
  - alto: 36–42 fps;
  - médio: 45–60 fps (o teto de 60 é a trava do macOS);
  - baixo: 47–60 fps.
- **Corredor:** é o ponto mais caro. A investigação apontou o SSAO (~5 ms) e a neblina (~3,5 ms).
- **A medição oscila entre execuções** porque o MacBook Air não tem ventoinha e reduz o desempenho quando esquenta. Não dá para fazer ajuste fino aqui.
- **Medição real:** o build Windows para o amigo do Allan (RTX 2050).

**Desempenho medido antes** (Mac M4, GPU de 8 núcleos)
- **Em 1080p:** 60 fps travados pelo V-Sync do macOS (não dá para desligar em janela).
- **Em 3840×1664** (6,4 MP, 3× o 1080p): 24–27 fps, ou seja, ~38–42 ms por quadro.
- **Extrapolando para 1080p:** ~12 ms por quadro (~80 fps) com neblina volumétrica e SSIL ligados.
- **Outros números:** VRAM de 1,2–1,3 GB; até ~800 draw calls na Sala de Rádio (alto para greybox; a otimizar).
- **Limites da medição:**
  - o tempo de GPU por viewport não funciona no Metal;
  - **o PC-alvo (GTX 1660) e o Steam Deck ainda não foram medidos.**

### 12/10/2026 — Fase 0 (pré-produção)

- **Documentos:** TECH_DESIGN, MISSION_01, ART_BIBLE, ASSET_LIST e CREDITS.
- **Teste de estilo:** console de rádio e microfone, 57 créditos. Capturas em `docs/screens/`.
- **Portão A (respostas do Allan):**
  - (a) só legendas com rádio processado;
  - (d) aprovados os 6 equipamentos da estação antes de 11/11;
  - (e) downloads liberados;
  - (b) o nome fica "DEAD AIR" como nome de trabalho até o Portão C.

### 11/10/2026 — Preparação do ambiente

- Godot 4.6.2, git + LFS (repositório privado `amthedev/dead-air`), pipeline do Meshy, ferramenta de captura e importação.

## Em andamento

- **Robô, etapas que faltam (parado por falta de créditos, 14/10):** mecanismos do túnel (volante emperra e cede, travas, veneziana), suporte para 3 repetidores, esteiras. O braço (etapa 1) está no commit f81d346. A edição pela metade da etapa 2 está guardada em `dev/out/wip/fixtures_partial.patch` (não aplicada).
- **Física de máquina (`Motion`):** pronta e aplicada na estação (823f00c, 09fdc27, f404052). Ainda falta: Linha K (fita duplicada 1,2 s, disjuntor do laboratório, carrossel), elevador do robô e etapas "Small timing", "Operator" e "Hellem" do roteiro `station-finish`.
- **Outra sessão:** braço do operador com a lanterna, lanterna da Hellem e Hellem bebendo.

Nada. Esperando o Allan jogar o capítulo 2.

## Decisões

| Data | Decisão | Por quê |
|---|---|---|
| 11/10/2026 | Godot 4.6 em vez de Unreal 5 | A IA edita tudo em texto e testa sozinha; o Unreal não cabe no disco nem na RAM. |
| 11/10/2026 | Estilo realista sombrio | Escolha do Allan. |
| 11/10/2026 | Sem o MCP do Meshy; só o `meshy.py` | Ledger, reserva e downloads garantidos. |
| 12/10/2026 | Simulação pura + intenções; os nós só leem e enviam | Testes headless, determinismo, replay, save sem estado escondido. |
| 12/10/2026 | Conteúdo de missão em JSON | Diff legível e validação por teste. |
| 12/10/2026 | Feeds = sets 3D em SubViewport; gravação = set + linha do tempo | Estado vindo da simulação; custo baixo. |
| 12/10/2026 | Relógio 1 s = 2 s de jogo, com saltos nas ações demoradas | Pressão sem frenesi. |
| 12/10/2026 | Mara com paciência e persuasão por evidência | Pilar "Decidir"; a pressão vem da personagem. |
| 12/10/2026 | Voz da Mara: legendas + rádio processado (procedural) | Decisão do Allan no Portão A. |
| 12/10/2026 | Diálogos da M1 gerados pela simulação, sem o Dialogue Manager | As falas são disparadas por eventos e as respostas montadas a partir das evidências; o DM não acrescentava nada aqui. Ele fica instalado para conversas autorais nos capítulos seguintes. |
| 12/10/2026 | Depois de Mara chegar, o tempo acelera até o Eco | Evita até ~20 min reais de espera sem decisão. |
| 12/10/2026 | **Portão B aprovado pelo Allan sem playtest humano**; seguir para a Fase 3 | Decisão do Allan ("não quero teste ainda, quero avançar"). Risco registrado: a diversão foi avaliada só pelo autoteste (`PLAYTEST_01.md`). |
| 12/10/2026 | Fase 3: lotes A–D do Meshy aprovados (559 créditos) | Aprovação do Allan. Usa os créditos que vencem em 11/11; ~160 ficam de reserva para refazer. |
| 12/10/2026 | Teste de PC com o amigo do Allan (RTX 2050) via build Windows; sem Steam Deck por enquanto | Hardware disponível. A 2050 fica abaixo do alvo (GTX 1660), então se rodar bem lá, roda no alvo. |
| 12/10/2026 | Estação montada por código (`StationBuilder`), não em `.tscn` à mão | Rápido de iterar em texto; na Fase 3 entram o kit modular e as texturas CC0. |
| 12/10/2026 | Fase 4 começa sem o Portão C formal | Pedido do Allan ("depois que terminar começa a fase 4"). |
| 12/10/2026 | Cap. 2: registrador na Sala de Rádio e religador no B | Assim o experimento a dois (Mara + jogador) é necessário: sozinho, o B religa antes de o jogador voltar às câmeras. |
| 12/10/2026 | Cap. 3: dedução por linha do tempo com duas cordas e conferência que só diz "fecha / N fora do lugar" | Ordem por causa e efeito sem dar a resposta; o custo de 2 min por conferência desestimula tentativa e erro. |
| 12/10/2026 | Cap. 3: o Teo só sai depois das 03:20 e espera no máximo até 03:50 | Antes das 03:20 daria para passar pelo bonde antes de a linha voltar (02:44) e pular o capítulo; o limite de 03:50 é o que torna "Perdidos" possível. |
| 12/10/2026 | Cap. 4: a galeria é construída a partir do mesmo grafo em que a simulação calcula o sinal | O túnel que o robô dirige é exatamente o que os testes medem; mudar a galeria é mudar um JSON. |
| 12/10/2026 | Cap. 4: vídeo do laboratório exige sinal 0,38 | Medido: sem a antena o melhor arranjo dá 0,36; com ela e os repetidores nas curvas, 0,50. A antena (que custa a cicatriz) vira a escolha que decide. |
| 12/10/2026 | Cap. 5: provas que passaram pela Linha K são "queimadas" pelo ENSAIO | O jogo ensinou a conferir a cadeia de cada sinal; no fim, essa regra decide a negociação. |
| 12/10/2026 | Cap. 5: desfecho decidido depois dos 3 minutos do Eco | O final oculto acontece dentro do Eco (o quadro de D1 aberto) e a transmissão precisa aguentar o Eco inteiro. |
| 12/10/2026 | Sem seleção de capítulo: Continuar / Novo turno, e a próxima noite no fim de cada uma | Pedido do Allan ("a história tem que seguir sozinha"). |
| 12/10/2026 | Cap. 2: CAM-03 ligada em K (só na apresentação) | A prova mais forte de K8 é ver a CAM-03 viva com o B aberto. A simulação continua com o `cam03` no B para o quadro. |

## Problemas abertos

- **Disco:** em 12/10 o Allan liberou espaço, e agora são 65 GB livres. O alerta de 10 GB continua valendo.

- **Deck de fita provisório:** textura borrada. Refazer na Fase 3 (conceito frontal 1:1, ~39 créditos).
- **Arquivo da CAM-02** (Mara às 02:10) ainda não está implementado. Não é necessário para resolver a missão.
- **Draw calls:** até ~800. Mesclar a geometria estática (`StationBuilder`) antes da Fase 3.
- **Desempenho no PC e no Steam Deck:** não medido.
  - O Allan não tem Steam Deck; só o MacBook M4.
  - Um amigo dele com **RTX 2050** (notebook, 4 GB de VRAM) pode testar um build Windows. Para isso é preciso instalar os export templates (~1 GB) e gerar o build.
  - A VRAM medida (1,2–1,3 GB) cabe nos 4 GB.
  - A RTX 2050 é mais fraca que a GTX 1660 do alvo, então serve como teste de "PC fraco".
  - O Steam Deck fica sem medição real por enquanto.
- **Export templates do Godot** não instalados (~1 GB). Por enquanto se joga pelo comando; o `.app` vem na fase de build.
- **Painel do console de rádio:** leve aspecto amassado de perto (normal map do Meshy).
- **Concreto:** procedural (provisório); CC0 na Fase 3.

## Créditos do Meshy

- **Saldo:** confira com `meshy.py balance`, porque o Allan também usa o site. Em 12/10, depois do capítulo 2: **322** (22 mensais + 300 permanentes). Renova em 11/11/2026.
- **Ledger:** 326 no total. Fase 0: 57. Equipamentos: 264 (6 conceitos de 9 + 6 modelos de 30 + 1 nova tentativa de 30). Teste do pipeline: 5.
- **Diferença de 36:** uso do Allan no site do Meshy (confirmado em 12/10). A conta é compartilhada, então sempre conferir o saldo real antes de um lote.

## Personagens: poses do Meshy (15/10/2026, sessão de animação)
- Toda pose vem do Meshy (text-to-motion no rig de cada um); o código só cruza os clipes (0,35 s) e põe o objeto na mão. IK de braço, GripAim, ArmRelax e LampAim saíram.
- Lanterna nova em ângulo (MX-991, `props/flashlight_angle`): o punho de polegar para cima a segura com a lente para a frente.
- 1ª pessoa: cópia só do braço direito, deslocada inteira para a tela.
- Hellem: sombreado suavizado (`smooth` no `mara.glb`), caminhada e idle próprios do Meshy com os braços junto ao corpo.
- Falta: operador ao desligar a lanterna (some da mão), giro com a lanterna (tronco tomba), Hellem pegando a lanterna da alça (`z/lamp_take`), corte seco ao entrar em `z/torch_idle` no modo `--hellem`, cabeça da lanterna pouco visível em 1ª pessoa.

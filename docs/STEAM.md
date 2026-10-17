# DEAD AIR na Steam — pacote de lançamento (Fase 5)

_O que já está pronto no jogo, o que só o Allan pode fazer no Steamworks e os textos e artes da loja. Atualizado em 17/10/2026._

## 1. Já pronto no jogo

| Item | Onde | Situação |
|---|---|---|
| Versões **Windows 64** e **Linux 64** (Steam Deck roda a de Linux) | `export_presets.cfg`, saída em `builds/` | Exportam sem erro. Pacote de dados com 1,52 GB. |
| **GodotSteam 4.23.1** (GDExtension) | `addons/godotsteam` | Carrega no editor e nas versões exportadas. |
| **Conquistas** (14) | `data/steam.json`, `scripts/autoload/steam_service.gd` | Destravam ao fim de cada noite. As regras têm testes. |
| **Status para amigos** ("Dia 5 · 03:12") | `SteamService.presence_text()` | Atualiza a cada 30 s. |
| **Teclado na tela do Steam Deck** | nome do operador, no menu | Abre o teclado flutuante da Steam. |
| **Controle** | todas as ações e os menus | Cursor virtual nos consoles; os menus têm foco. Testado a 1280×800. |
| **Ícone** e abertura em preto | `assets/icon.png`, `project.godot` | |
| **App de teste** | `data/steam.json`: `"app_id": 480` | 480 é o app de teste da Valve (Spacewar). **Trocar pelo ID do DEAD AIR** quando ele existir. |

A Steam só é usada no jogo exportado (marca `steam`). O editor e os testes nunca a acionam.

## 2. O que só o Allan pode fazer (em ordem)

1. **Conta Steamworks** (partner.steamgames.com) e a taxa de **US$ 100** por app.
   - Se o jogo sair **gratuito** (plano inicial), a taxa não volta; o preço é decisão do Allan (a revisão R3b sugere US$ 7,99).
2. **Criar o app** e mandar o **App ID**. Eu coloco em `data/steam.json` e gero as versões de novo.
3. **Conquistas:** criar as 14 com os nomes de API exatos da seção 3. Os ícones já estão prontos, em 64×64: `dev/out/store/achievements/<API>.png` (colorido) e `<API>_locked.png` (cinza).
4. **Steam Cloud → Auto-Cloud**, sem código:
   - **Três caminhos, nunca `*` na pasta inteira.** A pasta do jogo também guarda `shader_cache/` e `vulkan/` (cerca de 200 arquivos, compilados para a placa de vídeo de cada máquina) e `logs/`. Com `*` recursivo, isso passa da cota de 100 arquivos, o Steam mostra "não foi possível sincronizar" e um PC mandaria o cache de shaders dele para o Steam Deck.
   - **Windows** (raiz `WinAppDataRoaming`):
     - subpasta `Godot/app_userdata/DEAD AIR`, padrão `campaign.json`, não recursivo;
     - subpasta `Godot/app_userdata/DEAD AIR`, padrão `settings.cfg`, não recursivo;
     - subpasta `Godot/app_userdata/DEAD AIR/saves`, padrão `*.json`, não recursivo.
   - **Linux / Steam Deck:** não repita os caminhos. Em "Root Overrides", crie um: raiz original `WinAppDataRoaming`, sistema `Linux`, nova raiz `LinuxXdgDataHome`, trocando o caminho `Godot/app_userdata/DEAD AIR` por `godot/app_userdata/DEAD AIR` (no Linux a pasta é minúscula). Assim o mesmo save anda entre o PC e o Deck.
   - **O que vai para a nuvem:** `saves/*.json` (os saves), `campaign.json` (as escolhas de cada noite, que o capítulo 5 lê) e `settings.cfg` (inclui o nome do operador). Os `.bak` e `.tmp` do save seguro ficam só na máquina.
   - **Cota:** 1 MB e 10 arquivos sobram (hoje são 4 arquivos, de menos de 50 KB).
5. **Depots:**
   - Windows: conteúdo de `builds/windows/`, executável `DeadAir.exe`;
   - Linux: conteúdo de `builds/linux/`, executável `DeadAir.x86_64`.
   - **Não** subir um `steam_appid.txt`.
6. **Questionário de conteúdo, com a divulgação de IA obrigatória.** Texto na seção 5.
7. **Classificação etária (IARC):** responder o questionário. Sugestões na seção 5.
8. **Preço:** decisão do Allan (plano inicial: gratuito; sugestão da revisão R3b: US$ 7,99). Revisar a página, enviar para a revisão da Valve e publicar.

## 3. Conquistas (nomes de API → nomes e descrições)

| API | PT | EN | Como ganha |
|---|---|---|---|
| `NIGHT1_CROSSING` | Travessia | The Crossing | No Dia 3 (1ª noite), a Hellem atravessa a ponte antes do Eco. |
| `NIGHT1_LONG_WAY` | O Caminho Longo | The Long Way | No Dia 3 (1ª noite), a Hellem chega pela rota longa. |
| `NIGHT2_CUT` | Corte | The Cut | No Dia 4 (2ª noite), a Linha K é cortada. |
| `NIGHT3_AURORA` | Rua Aurora | Aurora Street | O grupo do Teo sai pela Rua Aurora. |
| `NIGHT3_ALIVE` | Ninguém Ficou Para Trás | No One Left Behind | O grupo do Teo sobrevive ao Dia 5 (3ª noite) (Aurora, Viaduto ou Ficaram). |
| `NIGHT4_MASTER_TAPE` | Fita-Mestra | Master Tape | A fita-mestra volta do laboratório 49/K. |
| `NIGHT4_ROBOT_HOME` | De Volta à Doca | Back to the Dock | O robô volta da Linha K no Dia 6 (4ª noite). |
| `ENSAIO_SILENCED` | Sem Domínio | No Hold | O domínio do ENSAIO chega a zero. |
| `ENDING_SILENCE` | Silêncio | Silence | Final: a Linha K cortada nos três pontos. |
| `ENDING_ON_AIR` | No Ar | On Air | Final: a transmissão fica no ar durante o Eco. |
| `ENDING_OPERATOR` | Operador | Operator | Final: a estação ensaia a cidade para sempre. |
| `ENDING_BEFORE` | Antes do Silêncio | Before the Silence | Final oculto. **Marcar como "oculta" no Steamworks.** |
| `THE_WEEK` | A Semana | The Week | Terminar as cinco noites. |
| `ALL_ENDINGS` | Todas as Frequências | All Frequencies | Ver os quatro finais. |

## 4. Artes da loja (`dev/out/store/`)

Renderizadas do próprio jogo: a sala de rádio às 4 da manhã, sem ninguém na porta (a silhueta saiu em 17/10: vendia o jogo como um FNAF; as versões com ela ficaram em `old_figure/`), e o logo na fonte do título (Barlow Condensed, licença OFL).

| Arte | Tamanho | Arquivo |
|---|---|---|
| Header Capsule | 920×430 | `header_capsule.png` |
| Small Capsule | 462×174 | `small_capsule.png` |
| Main Capsule | 1232×706 | `main_capsule.png` |
| Vertical Capsule | 748×896 | `vertical_capsule.png` |
| Page Background (opcional) | 1438×810 | `page_background.png` |
| Library Capsule | 600×900 | `library_capsule.png` |
| Library Hero (sem texto) | 3840×1240 | `library_hero.png` |
| Library Logo (PNG transparente) | 1280×720 | `library_logo.png` |
| Screenshots (mínimo 5, 1920×1080) | 1920×1080 | `screenshot_*.png` |

O trailer está em `dev/out/trailer` (feito pela outra sessão).

Para refazer as artes:
- **capas:** `tools/store/capsules.py`, a partir das renderizações de `dev/key_art.tscn`;
- **ícones das conquistas:** `tools/store/achievement_icons.py`.

## 5. Textos

_Proposta da revisão R3b (17/10), sem spoiler da noite 4 e sem prometer o que não existe: **aguarda a aprovação do Allan** (texto, preço e data são dele). A versão anterior dizia "a voz que responde no rádio é a sua" e "você não sai da sala"._

### Descrição curta (até 300 caracteres; PT 249, EN 246)

**PT:** Quatro da manhã na RK-7, a última estação de retransmissão de uma cidade que se calou. Cruze rádio, câmeras, sensores e fitas para descobrir qual sinal mente e guiar quem ainda está lá fora até o próximo Eco. Só que uma das fitas foi gravada amanhã.

**EN:** Four in the morning at RK-7, the last relay station of a city gone silent. Cross-check radio, cameras, sensors and tapes to find which signal is lying, and guide the people still out there to the next Echo. One of the tapes was recorded tomorrow.

### Descrição longa (PT)

DEAD AIR é um suspense de investigação em primeira pessoa, sem combate e sem sustos de pular da cadeira. Durante cinco noites, do terceiro ao sétimo dia, você opera a RK-7: o rádio, a energia, as câmeras de rua, as fitas antigas e um robô de manutenção que desce aonde ninguém aguenta respirar.

- **Todo sinal tem uma origem.** Duas telas que concordam podem estar repetindo a mesma mentira. O Quadro de Sinais mostra quem viu, quem copiou e o que não bate.
- **A energia é curta.** Ligar uma câmera pode apagar outra; o que você deixa no escuro também conta.
- **Gente de verdade do outro lado.** A Hellem atravessa a cidade com um rádio e decide se confia em você. O grupo do Teo está preso no hospital.
- **Uma regra nova por noite:** uma ponte que pode cair, uma energia que não está na planta, uma câmera que mostra duas versões da mesma rua, um túnel que a planta esconde e, por fim, uma voz que discute com você.
- **Quatro finais, um deles escondido.** O que você descobre ao longo da semana muda o que você consegue fazer no fim.

Cerca de 3 a 4 horas para a primeira semana. Vozes em português do Brasil; em inglês, textos e legendas.

### Long description (EN)

DEAD AIR is a first-person investigation thriller with no combat and no jump scares. For five nights, from the third day to the seventh, you run RK-7: the radio, the power, the street cameras, the old tapes, and a maintenance robot that goes where no one can breathe.

- **Every signal comes from somewhere.** Two screens that agree may be repeating the same lie. The Signal Board shows who saw it, who copied it, and what doesn't add up.
- **Power is short.** Turning one camera on may turn another off; what you leave in the dark counts too.
- **Real people on the other end.** Hellem crosses the city with a radio and decides whether to trust you. Teo's group is trapped in the hospital.
- **A new rule every night:** a bridge that may fall, a power line that is not on the plans, a camera showing two versions of the same street, a tunnel the map hides, and, at last, a voice that argues with you.
- **Four endings, one of them hidden.** What you uncover during the week changes what you can do at the end.

About 3–4 hours for a first week. Voices in Brazilian Portuguese; English text and subtitles.

### Divulgação de IA (questionário de conteúdo da Steam)

**PT:** Conteúdo gerado com IA durante o desenvolvimento, sempre revisado e ajustado à mão (o jogo não gera nada com IA enquanto é jogado):
- modelos 3D de objetos, equipamentos e personagens, suas imagens de conceito e as animações dos personagens (Meshy);
- parte dos efeitos sonoros: passos, respiração, sussurros, fogo e ruídos da estação (Stable Audio Open, rodando localmente);
- vozes: parte das falas da Hellem é gravada por uma atriz (Hellem Virgilia); as demais falas da Hellem e as vozes do Teo, do operador e das transmissões foram sintetizadas com IA (Chatterbox, rodando localmente). A voz do operador e do Teo foi clonada, com autorização, da voz do próprio desenvolvedor.

**EN:** Content generated with AI during development, always reviewed and adjusted by hand (the game generates no AI content while it is played):
- 3D models of props, equipment and characters, their concept images and the characters' animations (Meshy);
- some of the sound effects: footsteps, breathing, whispers, fire and station noises (Stable Audio Open, run locally);
- voices: some of Hellem's lines are performed by a voice actress (Hellem Virgilia); her other lines and the voices of Teo, the operator and the broadcasts were synthesised with AI (Chatterbox, run locally). The operator's and Teo's voice was cloned, with consent, from the developer's own voice.

### Classificação etária (sugestões para o IARC)

- Suspense psicológico e medo.
- Violência: nenhuma do jogador. Há referências a pessoas feridas e a um incêndio, visto por câmera.
- Sem sangue explícito, sem palavrões fortes, sem conteúdo sexual, sem apostas e sem compras no jogo.

### Requisitos (estimativa; confirmar no PC do amigo, RTX 2050)

| | Mínimo | Recomendado |
|---|---|---|
| Sistema | Windows 10 64-bit / SteamOS | Windows 10/11 64-bit |
| Processador | 4 núcleos, 3 GHz | 6 núcleos |
| Memória | 8 GB | 16 GB |
| Vídeo | GTX 1060 6 GB / RX 580 (Vulkan) | RTX 2060 / RX 6600 |
| Disco | 3 GB | 3 GB SSD |

### Tags sugeridas

Psychological Horror, Investigation, Mystery, Detective, Story Rich, Atmospheric, First-Person, Multiple Endings, Choices Matter, Sci-fi, Thriller, Puzzle, Dark, Singleplayer, Short.

(Sem "Simulation", que atrai quem quer simulador; "Free to Play" só se o Allan decidir lançar grátis. Proposta da revisão R3b.)

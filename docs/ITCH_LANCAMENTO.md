# DEAD AIR: LAST TRANSMISSION — publicar no itch.io

_Tudo pronto pra você subir e clicar. Preço definido pelo Allan: **US$ 24,99**. Só o Allan publica (conta, preço e publish são dele)._

## 1. Os arquivos pra subir

Três zips prontos em `builds/itch/` (cada um ~1,1 GB):

| Plataforma | Arquivo | O que tem dentro |
|---|---|---|
| Windows | `builds/itch/DeadAir-win64.zip` | `DeadAir.exe`, `DeadAir.pck`, `steam_api64.dll`, `libgodotsteam…dll` |
| Linux / Steam Deck | `builds/itch/DeadAir-linux.zip` | `DeadAir.x86_64`, `DeadAir.pck`, as duas `.so` |
| macOS | `builds/itch/DeadAir-mac.zip` | `DeadAir.app` (Apple Silicon + Intel) |

Builds gerados em 17/10 em cima do main `53708ae`, já com a correção do capítulo 4 (Teo e sobreviventes não ficam mais em bind pose). As 5 noites passam no autoplay, 0 jogadas recusadas, sem erro de script.

## 2. Passo a passo no itch (você logado como Allan)

1. **Dashboard → Create new project.**
2. **Title:** `DEAD AIR: LAST TRANSMISSION`
3. **Project URL:** `dead-air` (ou `dead-air-last-transmission`).
4. **Classification:** Games.
5. **Kind of project:** Downloadable.
6. **Pricing:** **Paid**, preço mínimo **US$ 24.99** (deixar "ou mais" se quiser aceitar doação maior).
7. **Uploads:** suba os três zips. Para cada um, marque a plataforma certa (ícone do Windows / Linux / macOS) e marque **"This file will be played in the browser" = NÃO**.
8. **Cole a descrição** da seção 3 abaixo.
9. **Genre:** Adventure (ou Simulation não — ver tags). **Tags:** seção 4.
10. **Community:** a seu gosto (comentários ligados ajuda no feedback inicial).
11. **Visibility & access:** deixe em **Draft** até revisar; depois **Public** para publicar.
12. (Opcional) **Cover image / screenshots:** em `dev/out/store/` há capa e 5 screenshots em inglês já aprovados por você.

> **Trava de ativação:** o jogo tem a trava de licença (você pediu pra manter). Os compradores precisam de uma chave. Gere as chaves com o `admin_cli.py` (`new-keys <n>`) e decida como entregar — ex.: no texto do download do itch, ou por e-mail. Se quiser, eu preparo o fluxo de entrega.

## 3. Descrição da página (PT + EN, revisada, sem spoiler)

### Descrição curta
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

### Divulgação de IA (coloque na página, no rodapé da descrição)
**PT:** Conteúdo gerado com IA durante o desenvolvimento, sempre revisado e ajustado à mão (o jogo não gera nada com IA enquanto é jogado): modelos 3D e animações (Meshy); parte dos efeitos sonoros (Stable Audio Open, local); vozes — parte das falas da Hellem por uma atriz (Hellem Virgilia), as demais e as vozes do Teo, do operador e das transmissões sintetizadas com IA (Chatterbox, local); a voz do operador e do Teo foi clonada, com autorização, da voz do próprio desenvolvedor.

## 4. Tags

Psychological Horror, Investigation, Mystery, Detective, Story Rich, Atmospheric, First-Person, Multiple Endings, Choices Matter, Sci-fi, Thriller, Puzzle, Dark, Singleplayer, Short.

## 5. Antes de clicar em Public — conferir

- [ ] Preço **US$ 24,99**.
- [ ] Os três zips subiram, cada um com a plataforma certa.
- [ ] A divulgação de IA está na página (o itch pede, e é o certo).
- [ ] Decidido como as **chaves de ativação** chegam ao comprador.
- [ ] A landing (deadair-dublagem) está coerente com o itch — **hoje ela anuncia Steam em 18/11**; se por ora é só itch, ajustar a landing antes de divulgar.

## 6. Publicar uma atualização depois do lançamento

O que o itch.io vende é o **launcher** (o programa com a tela de licença). O jogo em si (~1,6 GB) fica no
servidor, e o launcher baixa. Então uma atualização tem **duas partes**, e as duas precisam ir:

1. **O launcher novo no itch.io** (só quando o launcher muda). O que o itch vende é ele; o jogo do
   jogador é o pacote que ele baixa. Se o launcher continuar o mesmo, o jogador não precisa baixar
   nada do itch — o pacote novo chega pelo servidor.
2. **O pacote novo no servidor** (sempre). É o `.pck` que o launcher baixa depois do login.

**Publicar (no servidor do `dead-air-dublagem`):**

```bash
# 1. exportar o pacote novo (o .pck do jogo, sem os modelos fora do lugar)
#    e subir ele num lugar acessível (GitHub Releases, um bucket, o que você usar)
# 2. dizer ao servidor qual é o pacote novo e o aviso que o menu mostra:
ADMIN_KEY=... python3 admin_cli.py release 2.6 "https://.../DeadAir-2.6.pck" \
    --size 1590849472 --sha256 <sha256 do arquivo> \
    --notes "As vozes do Teo foram regravadas" \
    --page "https://allanmt-dev.itch.io/dead-air"
```

- `release` publica as duas coisas de uma vez: o **pacote** (o que o launcher baixa) e o **aviso**
  (a versão e as notas que aparecem no menu).
- O `--page` é opcional e é só um link a mais na janela de atualização.
- O **botão do aviso instala a versão nova sozinho**: o jogo entrega a sessão ao launcher, o launcher
  volta, baixa o pacote e abre o jogo de novo. O jogador não sai do jogo nem digita a senha.
  (Antes o botão abria a página de venda e a atualização só acontecia rodando o launcher de novo.)
- Para calcular o `--size` e o `--sha256`:

```bash
stat -f%z DeadAir-2.6.pck          # macOS
shasum -a 256 DeadAir-2.6.pck
```

- **A versão** (`2.6`) tem que ser a mesma nos dois lugares: no `application/config/version` do
  `project.godot` (o que o jogo mostra) e no `release` (o que o servidor anuncia).

# DEAD AIR: roteiro de dublagem

**Total: 216 falas, 4 vozes.**
Gerado de `data/i18n/` (as falas que o jogo realmente usa). **Grave em PT-BR**; a coluna EN fica de referência para uma versão em inglês.

## Regras para quem grava

- **Um arquivo por fala**, com o nome exato do código (ex.: `m01.mara.contact_1.wav`). É assim que o jogo acha o áudio.
- **Onde pôr no jogo:** `assets/audio/voice/pt_BR/` (e `assets/audio/voice/en/` para inglês), em `.ogg`, `.wav` ou `.mp3`. O jogo já toca sozinho: a fala começa junto com a legenda, a legenda espera a gravação acabar, o rádio sem energia corta a voz, e as fitas mostram o texto no ritmo da gravação. Fala ainda sem arquivo continua com o chiado de "voz de rádio", então dá para receber as gravações aos poucos.
- Formato: WAV ou FLAC, 48 kHz, 24 bits, mono, sala seca (sem eco, sem música, sem efeito). Rádio, chiado e fita são postos no jogo.
- **[NOME]** é o nome que o jogador digita. **Pule o nome** e emende a frase naturalmente (a legenda mostra o nome). Ex.: "Noite sete, [NOME]. Eu sei..." vira "Noite sete. Eu sei...".
- **[ruído]** / **[static]** e "..." = pausa ou falha do sinal: deixe o silêncio, não leia a palavra.
- Grave 2 ou 3 versões das falas mais importantes (marcadas pela emoção da cena); a gente escolhe.

## HELLEM: 112 falas (~1640 palavras)

Mulher, ~25–35 anos. Sobrevivente sozinha numa cidade apagada, falando pelo rádio com o operador. Cansada, com medo, mas teimosa e com vontade própria: discute, desconfia, às vezes ironiza. Nada de grito de filme de terror; o medo é contido, voz baixa, respiração. Carrega culpa por algo que aconteceu às 23:47.

| # | Quando | Arquivo | Fala (PT-BR) | EN (referência) | Nota |
|---|---|---|---|---|---|
| 1 | Noite 1 | `m01.mara.contact_1` | …alguém? Qualquer estação. Aqui é… meu nome é Hellem. Se tiver alguém ouvindo, fala qualquer coisa. | ...anyone? Any station. This is... my name is Hellem. If anyone's listening, say something. |  |
| 2 | Noite 1 | `m01.mara.contact_2` | Meu Deus. Uma voz. [NOME]… tá, [NOME]. De onde você está transmitindo? | God. A voice. [NOME]... okay, [NOME]. Where are you transmitting from? |  |
| 3 | Noite 1 | `m01.mara.where` | Estou na cabine de pedágio da Ponte Norte, lado leste. Choveu a noite toda. | I'm in the toll booth on the North Bridge, east side. It's been raining all night. |  |
| 4 | Noite 1 | `m01.mara.ask_gate` | O boletim da Defesa Civil diz que a ponte está livre. Tem um portão travado na pista. Você consegue abrir daí? | The Civil Defense bulletin says the bridge is clear. There's a locked gate on the road. Can you open it from there? |  |
| 5 | Noite 1 | `m01.mara.how_know` | Como você sabe? Você está vendo alguma coisa que eu não estou? | How do you know? Are you seeing something I'm not? |  |
| 6 | Noite 1 | `m01.mara.trust_me_ok` | …Tá. Não sei por quê, mas tá. | ...Fine. I don't know why, but fine. |  |
| 7 | Noite 1 | `m01.mara.trust_me_no` | Não. Eu preciso de mais do que isso. | No. I need more than that. |  |
| 8 | Noite 1 | `m01.mara.map_says` | A passarela? Tem uma placa enorme aqui: 'interditada'. | The walkway? There's a huge sign right here: 'closed'. |  |
| 9 | Noite 1 | `m01.mara.voice_q` | Essa gravação… de quem é essa voz? Parece alguém me avisando de muito longe. | That recording... whose voice is that? It sounds like someone warning me from very far away. |  |
| 10 | Noite 1 | `m01.mara.tunnel_water` | O túnel de serviço? Olhei pela grade. Está cheio d'água. | The service tunnel? I looked through the grate. It's full of water. |  |
| 11 | Noite 1 | `m01.mara.hears_pump` | Estou ouvindo um motor lá embaixo. Foi você? | I can hear a motor down there. Was that you? |  |
| 12 | Noite 1 | `m01.mara.overpass_ok` | O portão do pátio está acorrentado? Tá. Vou pelo viaduto. | The yard gate is chained? Okay. I'll take the overpass. |  |
| 13 | Noite 1 | `m01.mara.impatient` | Eu não posso ficar parada aqui muito tempo. | I can't stay out here much longer. |  |
| 14 | Noite 1 | `m01.mara.extend` | Dez minutos. Depois eu vou, com ou sem você. | Ten minutes. Then I'm going, with or without you. |  |
| 15 | Noite 1 | `m01.mara.leaves` | Vou voltar pelo pátio. Se puder me ajudar, me ajuda. | I'm going back through the yard. If you can help me, help me. |  |
| 16 | Noite 1 | `m01.mara.followed` | Tem alguém atrás de mim. Não… parou quando eu parei. | Someone's behind me. No... they stopped when I stopped. |  |
| 17 | Noite 1 | `m01.mara.echo_q` | Às quatro e doze o rádio morre, toda noite. Você sabe o que é isso? | At four twelve the radio dies, every night. Do you know what that is? |  |
| 18 | Noite 1 | `m01.mara.walkway_go` | Estou na passarela. Está balançando… não, sou eu que estou tremendo. | I'm on the walkway. It's shaking... no, that's me shaking. |  |
| 19 | Noite 1 | `m01.mara.tunnel_go` | A água baixou. Estou descendo. Fala comigo enquanto eu ando. | The water's down. I'm going in. Keep talking to me while I walk. |  |
| 20 | Noite 1 | `m01.mara.collapse` | Está tudo— [estrondo] | Everything's— [crash] |  |
| 21 | Noite 1 | `m01.mara.arrive` | Estou vendo uma porta com 'RK-7' pintado. É aqui? | I can see a door with 'RK-7' painted on it. Is this it? |  |
| 22 | Noite 1 | `m01.mara.recorder` | Eu trouxe uma coisa. Gravei tudo desde a evacuação. Acho que você precisa ouvir. | I brought something. I've recorded everything since the evacuation. I think you need to hear it. |  |
| 23 | Noite 1 | `m01.mara.last` | …estou vendo a estação… mas não é a… | ...I can see the station... but it isn't the... |  |
| 24 | Noite 1 | `m01.mara.elevator_wait` | Estou no elevador da Linha Norte. Está sem energia. Você consegue ligar daí? | I'm at the Linha Norte elevator. It's dead. Can you power it from there? |  |
| 25 | Noite 1 | `m01.mara.walkway_gate` | Estou no portão da passarela. Está trancado. Abre pra mim. | I'm at the walkway gate. It's locked. Open it for me. |  |
| 26 | Noite 1 | `m01.mara.deck_gate` | Tá, estou no portão da pista. Abre que eu vou. | Okay, I'm at the road gate. Open it and I'll go. |  |
| 27 | Noite 1 | `m01.mara.tunnel_wait` | Estou na escada do túnel. A água ainda está alta. Vou esperar. | I'm at the tunnel stairs. The water is still high. I'll wait. |  |
| 28 | Noite 1 | `m01.mara.safe` | (Hellem está segura. O tempo passa até o Eco...) | (Hellem is safe. Time passes until the Eco...) |  |
| 29 | Noite 1 | `m01.mara.why_not_deck` | Por que não a pista? O boletim diz que está livre. Primeiro me dá um motivo. | Why not the road? The bulletin says it's clear. Give me a reason first. |  |
| 30 | Noite 1 | `m01.mara.deck_no` | Você mesmo disse que a pista não é segura. Não vou por ali. | You told me yourself the road isn't safe. I'm not going that way. |  |
| 31 | Noite 1 | `m01.mara.not_proof` | Isso não me diz nada sobre a pista. | That doesn't tell me anything about the road. |  |
| 32 | Noite 1 | `m01.mara.two_vs_one` | Um sensor contra a câmera E o boletim? Isso é dois contra um. | One sensor against the camera AND the bulletin? That's two against one. |  |
| 33 | Noite 1 | `m01.mara.camera_old_but` | Tá, a câmera mostra uma imagem velha. Isso não quer dizer que a ponte quebrou. | Fine, the camera is showing an old picture. That doesn't mean the bridge is broken. |  |
| 34 | Noite 1 | `m01.mara.doubt_ok` | ...Tá. Se o boletim só repete a câmera, é o seu sensor contra uma foto. Não vou arriscar a pista. | ...Okay. If the bulletin only repeats the camera, it's really just your sensor against a picture. I won't risk the road. |  |
| 35 | Noite 1 | `m01.mara.doubt_camera` | A câmera está congelada e o sensor diz que está tremendo? Então eu não piso nessa pista. | The camera is frozen and the sensor says it's shaking? Then I'm not setting foot on that road. |  |
| 36 | Noite 1 | `m01.mara.doubt_tape` | Você viu cair na fita? ...Tá. Pela pista não. | You saw it come down on tape? ...Okay. Not the road. |  |
| 37 | Noite 1 | `m01.mara.doubt_robot` | Uma trinca no pilar? Então esquece a pista. O que mais tem? | A crack in the pier? Then forget the road. What else is there? |  |
| 38 | Noite 1 | `m01.mara.walkway_mid` | Metade. Não olha pra baixo, Hellem. Não olha pra baixo. | Halfway. Don't look down, Hellem. Don't look down. |  |
| 39 | Noite 1 | `m01.mara.west_bank` | Estou na margem oeste. As ruas aqui estão... quietas demais. Até pra isso. | I'm on the west bank. The streets here are... too quiet. Even for this. |  |
| 40 | Noite 1 | `m01.mara.tunnel_mid` | Água pelo tornozelo. Está um breu. Continua falando. | Water to my ankles. It's pitch black. Keep talking. |  |
| 41 | Noite 1 | `m01.mara.yard_street` | De volta na rua do pátio. Fico ouvindo passos que param quando eu paro. | Back on the yard street. I keep hearing footsteps that stop when I stop. |  |
| 42 | Noite 1 | `m01.mara.rail_bridge` | Ponte ferroviária. O vento aqui em cima é forte. Quase do outro lado. | Rail bridge. The wind up here is strong. Almost across. |  |
| 43 | Noite 1 | `m01.mara.canal_crawl` | Não sinto o braço esquerdo. Estou saindo da água. Devagar. | I can't feel my left arm. I'm getting out of the water. Slowly. |  |
| 44 | Noite 1 | `m01.mara.paper_vs_sign` | Um papel do ano passado contra a placa que está na minha frente? Me mostra que a passarela aguenta HOJE. | A paper from last year against the sign in front of me? Show me the walkway holds TODAY. |  |
| 45 | Noite 1 | `m01.mara.voice_not_walkway` | Uma voz numa fita dizendo que a passarela aguenta não é a passarela aguentando. Me mostra alguma coisa de hoje: o extensômetro, o seu robô, qualquer coisa. | A voice on a tape saying the walkway holds isn't the walkway holding. Show me something from tonight: the strain gauge, your robot, anything. |  |
| 46 | Noite 1 | `m01.mara.accept_deck` | Pela pista, então. Como diz o boletim. | The road, then. Like the bulletin says. |  |
| 47 | Noite 1 | `m01.mara.accept_walkway` | A passarela, com placa e tudo. Tá… vou confiar em você. | The walkway, sign and all. Okay... I'm trusting you on this. |  |
| 48 | Noite 1 | `m01.mara.accept_tunnel` | O túnel, então. Vou até a escada ver a água. | The tunnel, then. I'll go down to the stairs and look at the water. |  |
| 49 | Noite 1 | `m01.mara.accept_long` | Pelo pátio, então. Vai ser longo. Fica comigo no rádio. | Through the yard, then. It's going to be long. Stay with me on the radio. |  |
| 50 | Noite 2 | `m02.mara.meter_odd` | O ponteiro do gerador mexeu. Ninguém ligou nada. | The generator needle just moved. Nobody switched anything on. |  |
| 51 | Noite 2 | `m02.mara.on_it` | Tô indo. | On my way. |  |
| 52 | Noite 2 | `m02.mara.sleepy` | ...Tá. Me dá um segundo. Minha cabeça tá pesada. | ...Okay. Give me a second. My head is heavy. |  |
| 53 | Noite 2 | `m02.mara.busy` | Uma coisa de cada vez. Ainda tô na anterior. | One thing at a time. I'm still on the last one. |  |
| 54 | Noite 2 | `m02.mara.no` | Não. | No. |  |
| 55 | Noite 2 | `m02.mara.b_off` | Alimentador B desligado. As câmeras devem ter apagado. O que você tá vendo? | Feeder B is off. Cameras should be dark now. What do you see? |  |
| 56 | Noite 2 | `m02.mara.b_on` | B religado. | B is back on. |  |
| 57 | Noite 2 | `m02.mara.breaker` | Disjuntor rearmado. Voltou a luz. | Breaker reset. Lights are back. |  |
| 58 | Noite 2 | `m02.mara.meter` | O amperímetro marca nove. As chaves do painel somam oito. Tem alguma coisa bebendo uma unidade. | Ammeter says nine. The switches on the panel add up to eight. Something's drinking one unit. |  |
| 59 | Noite 2 | `m02.mara.do_it_yourself` | Quer leitura? Vem ler você. | You want a reading? Come read it yourself. |  |
| 60 | Noite 2 | `m02.mara.found_door` | Tem um cabo marcado 'K' na calha. Ele entra na parede do arquivo... atrás da estante tem uma porta. Soldada. Não tá em planta nenhuma. | There's a cable marked 'K' in the tray. It goes into the archive wall... behind the shelf there's a door. Welded shut. It's not on any plan. |  |
| 61 | Noite 2 | `m02.mara.air` | O ar aqui tá grosso. A ventilação tá desligada? | The air in here is thick. Is the ventilation off? |  |
| 62 | Noite 2 | `m02.mara.generator` | Você desligou o gerador? ...E aquilo continua puxando. Nem precisa da gente. | You shut the generator down? ...And that thing is still drawing. It doesn't even need us. |  |
| 63 | Noite 2 | `m02.mara.isolated` | S-49 aberta. Nosso medidor caiu. Mas o registrador ainda mostra K pulsando... tá rodando com outra coisa. | S-49 is open. Our meter dropped. But the recorder still shows K pulsing... it's running on something else. |  |
| 64 | Noite 2 | `m02.mara.cut` | Os pulsos pararam. A CAM-03 virou chuvisco. | The pulses stopped. CAM-03 just went to snow. |  |
| 65 | Noite 3 | `m03.mara.start` | Fiquei ouvindo a fita no sono. Aquela voz, dizendo amanhã. ...Que dia é hoje, [NOME]? | I kept hearing the tape in my sleep. That voice, saying tomorrow. ...What day is it, [NOME]? |  |
| 66 | Noite 3 | `m03.mara.teo_calling` | Tem alguém chamando em cento e cinquenta e um. A frequência de ontem. Sintoniza. | Someone's calling on one-fifty-one. The frequency from last night. Tune it in. |  |
| 67 | Noite 3 | `m03.mara.se07` | Seiscentos volts numa linha de bonde que ninguém usa há anos. Quem religa uma cidade às três da manhã? | Six hundred volts on a tram line nobody has used in years. Who switches a city back on at three in the morning? |  |
| 68 | Noite 3 | `m03.mara.saw_r5` | Espera. Volta. Aquela câmera. Quem era aquela, passando pelo bonde? | Wait. Go back. That camera. Who was that, walking past the tram? |  |
| 69 | Noite 3 | `m03.mara.t1` | Então, se forçarem aquela porta com o fio vivo... pega fogo. E a grade do metrô fecha com a fumaça. Eles ficam trancados do lado de fora às quatro e doze. | So if they force that door with the wire live... it burns. And the metro gate shuts behind the smoke. They'd be locked out at four-twelve. |  |
| 70 | Noite 3 | `m03.mara.archive_go` | O arquivo de aço? Vou procurar as plantas da tração. | The archive cabinet? I'll look for the traction plans. |  |
| 71 | Noite 3 | `m03.mara.drawer` | Achei. A SE-07 alimenta a linha doze, Rua Aurora. ...E a gaveta de baixo, estava emperrada. [NOME], está cheia de anotações de turno. Tudo com a mesma letra. O nome borrado em todas, do mesmo jeito. Numeradas. A última diz duzentos e treze. | Found it. SE-07 feeds line twelve, Rua Aurora. ...And the bottom drawer, it was jammed. [NOME], it's full of shift notes. All the same handwriting. The name smudged out on every one, the same way. Numbered. The last one says two hundred and thirteen. |  |
| 72 | Noite 3 | `m03.mara.look_go` | Deixa eu ver essa câmera. | Let me see that camera. |  |
| 73 | Noite 3 | `m03.mara.double` | Esse casaco é meu. Esse é o meu jeito de andar, eu sei como eu ando. ...Eu não tenho cicatriz, [NOME]. Eu não tenho cicatriz. | That's my coat. That's how I walk, I know how I walk. ...I don't have a scar, [NOME]. I don't have a scar. |  |
| 74 | Noite 3 | `m03.mara.fire` | Não. Não, não, não. É exatamente a imagem. | No. No, no, no. It's exactly the picture. |  |
| 75 | Noite 3 | `m03.mara.safe` | Eles conseguiram. Onze pessoas. ...Você acha que alguém fez isso por nós, da primeira vez? | They made it. Eleven people. ...Do you think anyone did that for us, the first time? |  |
| 76 | Noite 4 | `m04.mara.start` | Não consegui dormir, então reli a pasta K. Ordem 49/K. Tem a planta de uma galeria embaixo da cidade, e ela termina numa sala marcada 'LAB'. O robô conseguiria chegar lá. | I couldn't sleep, so I read the K folder again. Order 49/K. There's a plan of a gallery under the city, and it ends in a room marked 'LAB'. The robot could get there. |  |
| 77 | Noite 4 | `m04.mara.cut_go` | O maçarico está na oficina. Me dá uns minutos com aquela porta. | The torch is in the workshop. Give me a few minutes with that door. |  |
| 78 | Noite 4 | `m04.mara.scar` | Ai—! ...Não é nada. Uma lasca de escória. ...[NOME]. Face esquerda. É na face esquerda. Igual à mulher da câmera. | Ah—! ...It's nothing. A bit of slag. ...[NOME]. Left cheek. It's on my left cheek. Like the woman on the camera. |  |
| 79 | Noite 4 | `m04.mara.antenna_go` | Vou descer a antena comprida pelo poço. Me avisa quando o robô chegar na rampa. | I'll feed the long antenna down the shaft. Tell me when the robot's at the ramp. |  |
| 80 | Noite 4 | `m04.mara.antenna` | A antena desceu pelo poço, os quarenta metros de cabo. O robô deve ouvir a gente bem forte no pé da rampa agora. | Antenna's down the shaft, all forty metres of cable. The robot should hear us loud at the bottom of the ramp now. |  |
| 81 | Noite 4 | `m04.mara.truth_go` | Você quer me contar alguma coisa. Tá. Estou ouvindo. | You want to tell me something. Okay. I'm listening. |  |
| 82 | Noite 4 | `m04.mara.truth` | ...O seu nome num console embaixo da cidade. Uma gaveta cheia de anotações com a sua letra. E você está me contando antes de qualquer coisa te obrigar. ...Obrigada. | ...Your name on a console under the city. A drawer full of notes in your handwriting. And you're telling me before anything made you. ...Thank you. |  |
| 83 | Noite 4 | `m04.mara.lab` | É ali. É o laboratório. Tem um console lá dentro. Parece o nosso. | That's it. That's the lab. There's a console in there. It looks like ours. |  |
| 84 | Noite 4 | `m04.mara.battery` | A bateria do robô está abaixo de um terço. Se você quer ele de volta, dá meia-volta logo. | The robot's battery is under a third. If you want it back, turn it around soon. |  |
| 85 | Noite 4 | `m04.mara.k_fed` | As luzes baixaram. E o registrador pulou. Seja lá no que você ligou, alguma coisa do outro lado percebeu. | The lights just dimmed. And the recorder jumped. Whatever you plugged into, something on the other end noticed. |  |
| 86 | Noite 4 | `m04.mara.tape_home` | O robô voltou, com uma fita. ...Vou colocar para tocar. O que tiver nela, eu quero ouvir junto com você. | The robot's back, with a tape. ...I'm putting it on. Whatever is on it, I want to hear it with you. |  |
| 87 | Noite 4 | `m04.mara.confess` | ...Fui eu. D1, 23:47. Eu era a engenheira de plantão da rede. O laboratório estava derrubando o setor norte inteiro, então eu cortei o alimentador dele na mão. Um minuto depois, tudo calou. Andei três noites até você para dizer isso em voz alta. | ...It was me. D1, 23:47. I was the grid engineer on duty. The lab was dragging the whole north sector down, so I cut its feeder by hand. A minute later everything went quiet. I've walked towards you for three nights to say that out loud. |  |
| 88 | Noite 4 | `m04.mara.leave` | Responsável técnico: [NOME]. Você construiu isso. E me deixou atravessar aquela ponte. ...Eu vou embora. Não me chame. | Technical lead: [NOME]. You built this. And you let me walk across that bridge. ...I'm going. Don't call me. |  |
| 89 | Noite 4 | `m04.mara.k_dead` | A Sala K está apagada desde que você puxou o fusível. O robô usava aquele rack para ouvir a gente lá embaixo. ...Hoje ele vai estar numa linha bem mais fraca. A não ser que a gente desça uma antena pelo poço da K-49. | Sala K is dark since you pulled its fuse. The robot used that rack to hear us down there. ...It will be on a much weaker line tonight. Unless we put an antenna down the K-49 shaft. |  |
| 90 | Noite 5 | `m05.mara.start` | Última noite. Aconteça o que acontecer às quatro e doze, eu estou aqui. ...E você? | Last night. Whatever happens at four-twelve, I'm here. ...Are you? |  |
| 91 | Noite 5 | `m05.mara.voice` | Isso é... a sua voz. [NOME], é você. Em todos os alto-falantes. | That's... your voice. [NOME], that's you. On every speaker. |  |
| 92 | Noite 5 | `m05.mara.quiet` | Parou. ...Ainda está lá, dá para ouvir respirando nos alto-falantes. Mas parou de falar. | It stopped. ...It's still there, I can hear it breathing in the speakers. But it stopped talking. |  |
| 93 | Noite 5 | `m05.mara.confess` | Ela está falando de mim, então é melhor você ouvir de mim. D1, 23:47. Eu cortei à mão o alimentador do laboratório. O setor norte ia cair junto. Um minuto depois, a cidade calou. Andei três noites até você para dizer isso. | It's asking about me, so you should hear it from me. D1, 23:47. I cut the lab's feeder by hand. The north sector was going down with it. A minute later the city went silent. I've walked towards you for three nights to say that. |  |
| 94 | Noite 5 | `m05.mara.no_answer` | Não me olha assim. Eu não devo nada para essa voz. ...Nem para você. | Don't look at me like that. I don't owe that voice anything. ...Or you. |  |
| 95 | Noite 5 | `m05.mara.not_me` | Não sou eu. [NOME]. Eu estou bem aqui. Não sou eu. | That's not me. [NOME]. I'm right here. That's not me. |  |
| 96 | Noite 5 | `m05.fake.call` | [NOME]? Sou eu. Estou na ponte de novo, a passarela caiu. Vem me buscar. Por favor. Você sempre vem. | [NOME]? It's me. I'm at the bridge again, the walkway's gone. Come and get me. Please. You always come. | É o ENSAIO imitando a Hellem: mesma atriz, um pouco "perfeita demais", sem respirar. |
| 97 | Noite 5 | `m05.hellem_radio.call` | [NOME], é a Hellem — a de verdade, na faixa do Teo. Estou com o pessoal dele. Escuta: ela vai usar a minha voz. Se eu te chamar em cento e quarenta e sete, não sou eu. | [NOME], it's Hellem — the real one, on Teo's band. I'm with his people. Listen: it will use my voice next. If I call you on one-forty-seven, it isn't me. | A Hellem de verdade, pelo rádio do Teo, com pressa. |
| 98 | Noite 5 | `m05.mara.door_open` | Está aberta. O cabo K desce pelo poço. Se quiser cortar, o alicate está no gancho lá dentro. | It's open. The K cable goes down the shaft. If you want it cut, the cutters are on the hook inside. |  |
| 99 | Noite 5 | `m05.mara.descend_go` | Me dá a lanterna comprida. Vinte e cinco minutos para descer e voltar. Se eu não tiver subido às quatro e doze... não espera. | Give me the long torch. Twenty-five minutes down and back. If I'm not up at four-twelve... don't wait. |  |
| 100 | Noite 5 | `m05.mara.descend_no` | Lá embaixo? Por você? Hoje não. | Down there? For you? Not tonight. |  |
| 101 | Noite 5 | `m05.mara.descend_back` | Puxei. O disjuntor do laboratório. Tudo lá embaixo apagou de uma vez... e alguma coisa no escuro disse o meu nome com a sua voz. | I pulled it. The lab's breaker. Everything down there went dark at once... and something in the dark said my name in your voice. |  |
| 102 | Noite 5 | `m05.mara.broadcast` | Todas as frequências. Se tiver alguém lá fora, está ouvindo você agora. Você de verdade. | Every frequency. If anyone's out there, they're hearing you now. The real you. |  |
| 103 | Noite 5 | `m05.mara.last` | Seis minutos. Seja lá o que você vai fazer... estou feliz que foi você no rádio. | Six minutes. Whatever you're about to do... I'm glad it was you on the radio. |  |
| 104 | Noite 5 | `m05.hellem.epi_quiet` | Tá ouvindo? Nada. É nada mesmo. | Do you hear that? Nothing. It's really nothing. |  |
| 105 | Noite 5 | `m05.hellem.epi_come` | Tá clareando. Vem, [NOME]. Você nunca viu isso de fora. | It's getting light. Come on, [NOME]. You've never seen it from outside. |  |
| 106 | Noite 5 | `m05.hellem.epi_air` | Tá funcionando. ...Agora é a sua voz lá fora. | It's working. ...That's your voice out there now. |  |
| 107 | Noite 5 | `m05.hellem.epi_leave` | Eu não vou ficar pra ver dar a volta de novo. ...Tchau, [NOME]. | I'm not staying to watch it go round again. ...Goodbye, [NOME]. |  |
| 108 | Noite 1 | `m01.mara.plan` | Meu plano: atravessar a ponte pela pista, direto, e pegar o elevador da Linha Norte do outro lado. Vinte minutos. Só preciso desse portão aberto. | My plan: straight over the bridge on the road, then the Linha Norte elevator on the other side. Twenty minutes. I just need that gate open. |  |
| 109 | Noite 1 | `m01.mara.accept_long_map` | O mapa diz que o portão oeste do pátio está aberto... Tá, volto pelo pátio. É longe. Fica comigo no rádio. | The map has the yard's west gate open... Fine, back through the yard. It's a long way. Stay with me on the radio. |  |
| 110 | Noite 1 | `m01.mara.long_how` | Voltar pelo pátio? É meia hora a mais na chuva. Me mostra que dá pra passar: a câmera do pátio, o mapa, alguma coisa. | Back through the yard? That's half an hour more in the rain. Show me the way is clear: the yard camera, the map, something. |  |
| 111 | Noite 1 | `m01.mara.long_trust_no` | Meia hora na chuva por um palpite? Não. Me mostra o pátio: a câmera, o mapa, qualquer coisa. | Half an hour in the rain on a hunch? No. Show me the yard: the camera, the map, anything. |  |
| 112 | Noite 2 | `m02.mara.k_duct` | Se esse cabo desce pro túnel de serviço, ele sai pelo duto velho da parede oeste... uns doze metros da base do robô. Manda o robô e olha pra esquerda. | If that cable gets down to the service tunnel, it comes out through the old duct in the west wall... about twelve metres from the robot's base. Send the robot and look left. |  |

## TEO: 47 falas (~742 palavras)

Homem, ~40–55 anos. Lidera um grupo de onze pessoas presas no subsolo de um hospital. Prático, responsável, voz firme de quem tenta manter os outros calmos; desconfia de ordens de um desconhecido. Só existe como voz no rádio.

| # | Quando | Arquivo | Fala (PT-BR) | EN (referência) | Nota |
|---|---|---|---|---|---|
| 1 | Noite 2 | `m02.teo.t1` | ...alguém nessa faixa? Aqui é o Teo, hospital central, quarto andar. Somos onze. O gerador aqui fica... [ruído] | ...anyone on this band? This is Teo, central hospital, fourth floor. There are eleven of us. The generator here keeps... [static] |  |
| 2 | Noite 2 | `m02.teo.t2` | ...Teo de novo. Toda noite às quatro e doze os monitores daqui mostram o mesmo corredor. Um corredor que a gente não tem. Com uma mesa de rádio. | ...Teo again. Every night at four twelve, the monitors here show the same hallway. A hallway we don't have. With a radio desk. |  |
| 3 | Noite 2 | `m02.teo.t3` | ...se a estação que fica respondendo estiver ouvindo: para de alimentar isso. Seja o que for, tá aprendendo nossas vozes. ...a saída da ala norte tá livre. Ala norte. | ...if the station that keeps answering is listening: stop feeding it. Whatever it is, it's learning our voices. ...the north wing exit is clear. North wing. |  |
| 4 | Noite 3 | `m03.teo.call` | ...RK-7? Alguém na RK-7? Aqui é o Teo, Hospital Central. Eu sei que alguém escuta essa faixa. | ...RK-7? Anyone at RK-7? This is Teo, Hospital Central. I know someone listens on this band. |  |
| 5 | Noite 3 | `m03.teo.call_2` | RK-7, responde se estiver me ouvindo. Somos onze. A gente sai hoje. | RK-7, answer if you can hear me. Eleven of us. We're leaving tonight. |  |
| 6 | Noite 3 | `m03.teo.where` | Você existe. Meu Deus. Descemos todo mundo pro subsolo depois de ontem — lá em cima, as pessoas param de responder às quatro e doze. Hospital Central, Rua Aurora. Tem uma câmera de trânsito na nossa fachada. Você consegue ver? | You're real. God. We moved everyone to the basement after last night — upstairs, people stop answering at four-twelve. Hospital Central, Rua Aurora. There's a traffic camera on our front. Can you see it? |  |
| 7 | Noite 3 | `m03.teo.plan` | Às três e meia a gente sai pela frente. A barricada tem um vão só, e o bonde doze está parado nele. A gente força as portas, atravessa o vagão, e são duzentos metros até a escada do metrô Aurora. Debaixo da terra antes das quatro e doze. | At half past three we go out the front. The barricade has one gap and tram twelve is sitting in it. We force the doors, walk through the car, and it's two hundred meters to the Aurora metro stairs. Underground before four-twelve. |  |
| 8 | Noite 3 | `m03.teo.tram_lights` | Ei — as luzes do bonde acenderam. Sozinhas. Essa linha está morta há anos. | Hey — the tram's lights just came on. By themselves. That line's been dead for years. |  |
| 9 | Noite 3 | `m03.teo.ask_quiet` | Tudo quieto lá fora. O bonde está no vão, portas fechadas, apagado. | Quiet out there. The tram's in the gap, doors shut, dark. |  |
| 10 | Noite 3 | `m03.teo.ask_lights` | O bonde está aceso por dentro. Zumbindo. Essa linha devia estar morta. | The tram's lit up inside. Humming. That line's supposed to be dead. |  |
| 11 | Noite 3 | `m03.teo.ask_fire` | Fumaça pra todo lado. O bonde ainda está queimando. | Smoke everywhere. The tram's still burning. |  |
| 12 | Noite 3 | `m03.teo.t15` | Quinze minutos. Todo mundo de sapato no pé. | Fifteen minutes. Everyone's got their shoes on. |  |
| 13 | Noite 3 | `m03.teo.leaving` | Estamos indo. Olha a gente nessa câmera. | We're going. Watch us on that camera. |  |
| 14 | Noite 3 | `m03.teo.leaving_late` | Não dá pra esperar mais. Vamos pelo bonde. | We can't wait any longer. We're going through the tram. |  |
| 15 | Noite 3 | `m03.teo.at_tram` | No bonde. O Caio já enfiou a barra na porta. | At the tram. Caio's got the bar in the door. |  |
| 16 | Noite 3 | `m03.teo.fire` | —uma LUZ, azul, tá— tá pegando fogo, o bonde— pra trás, PRA TRÁS— | —a LIGHT, blue, it's— it's burning, the tram's on fire— back, BACK— |  |
| 17 | Noite 3 | `m03.teo.gate_closed` | A grade do metrô desceu sozinha. Não dá pra passar. Voltando pra dentro. | The metro gate came down by itself. We can't get through. Going back inside. |  |
| 18 | Noite 3 | `m03.teo.fire_back` | Voltamos pro subsolo. A Rosa e o Caio não. Não sei onde eles estão. | We're back in the basement. Rosa and Caio aren't. I don't know where they are. |  |
| 19 | Noite 3 | `m03.teo.through` | Nada. Nem faísca. Atravessamos o vagão. | Nothing. No spark, nothing. We're through the car. |  |
| 20 | Noite 3 | `m03.teo.gate_down` | A grade do metrô está fechada. Estamos presos na rua. | The metro gate is down. We're stuck in the street. |  |
| 21 | Noite 3 | `m03.teo.aurora_safe` | Descemos a escada. Debaixo da terra. Os onze. ...Obrigado, RK-7. | We're down the stairs. Underground. All eleven. ...Thank you, RK-7. |  |
| 22 | Noite 3 | `m03.teo.yard_open` | Portão das ambulâncias aberto. Vamos dar a volta pelo viaduto. | Ambulance gate's open. Going round by the viaduct. |  |
| 23 | Noite 3 | `m03.teo.yard_shut` | O portão das ambulâncias está fechado. Dá pra abrir daí? Se não der, a gente arrebenta o cadeado — vai demorar. | The ambulance gate is shut. Can you open it from there? If not, we break the lock — that takes time. |  |
| 24 | Noite 3 | `m03.teo.viaduct_mid` | Embaixo do viaduto. Ninguém aqui fora. Nem um som. | Under the viaduct. Nobody out here. Not a sound. |  |
| 25 | Noite 3 | `m03.teo.viaduct_safe` | Descemos pela entrada do viaduto. Todos nós. Estamos embaixo. | Down at the viaduct entrance. All of us. We're under. |  |
| 26 | Noite 3 | `m03.teo.plan_aurora` | Esse já é o plano. Pelo bonde. | That's the plan anyway. Through the tram. |  |
| 27 | Noite 3 | `m03.teo.plan_viaduto` | ...Somos nós. Naquela imagem. Aquela é a jaqueta do Caio. Tá. Tá bom. Pelo pátio, dando a volta pelo viaduto. | ...That's us. In that picture. That's Caio's jacket. Okay. Okay. The yard way, round by the viaduct. |  |
| 28 | Noite 3 | `m03.teo.plan_ficar` | ...Tá. A gente aguenta aqui embaixo. Deus nos ajude quando o gerador acabar. | ...Alright. We ride it out down here. God help us when the generator goes. |  |
| 29 | Noite 3 | `m03.teo.hold_ok` | Tá. A gente espera a sua palavra. Mas não passa das quatro menos dez. | Okay. We wait for your word. But not past ten to four. |  |
| 30 | Noite 3 | `m03.teo.not_yet` | Antes das três e vinte não. A Ana ainda está no soro. A gente precisa desse tempo. | Not before three-twenty. Ana's still on the drip. We need the time. |  |
| 31 | Noite 3 | `m03.teo.going_now` | Indo agora. | Going now. |  |
| 32 | Noite 3 | `m03.teo.one_frame` | A sua câmera também mostra esse bonde inteiro, agora mesmo. Em qual eu acredito? | Your camera also shows that tram in one piece, right now. Which one do I believe? |  |
| 33 | Noite 3 | `m03.teo.dont_touch` | Então a linha está viva. A gente não encosta no fio. | So the line's live. Then we don't touch the wire. |  |
| 34 | Noite 3 | `m03.teo.trust_no` | Onze pessoas. Eu preciso de mais que a sua palavra. | Eleven people. I need more than your word. |  |
| 35 | Noite 3 | `m03.teo.why_yard` | Pelo pátio é o dobro do caminho, a céu aberto. Me dá um motivo. | The yard way is twice the distance, out in the open. Give me a reason. |  |
| 36 | Noite 3 | `m03.teo.why_stay` | Ficar? Lá em cima as pessoas somem às quatro e doze. Aqui embaixo o ar está acabando. Me dá um motivo. | Stay? Upstairs people disappear at four-twelve. Down here the air's going. Give me a reason. |  |
| 37 | Noite 3 | `m03.teo.leaving_replanned` | Plano novo, então. Passou das três e meia, não tem mais o que esperar: vamos agora. | New plan, then. Past half three there's nothing left to wait for: we're going now. |  |
| 38 | Noite 4 | `m04.teo.call` | RK-7? Teo. Estamos na plataforma da Aurora, os onze. No fim do túnel tem uma grade com cabos marcados K, e eles zumbem. Tem alguma coisa lá embaixo. | RK-7? Teo. We're on the Aurora platform, all eleven. At the end of the tunnel there's a grate with cables marked K, and they hum. Something's down there. |  |
| 39 | Noite 4 | `m04.teo.platform` | A gente está bem. Com frio. A grade fica no fim da plataforma; os cabos K passam por ela, e tem uma luz fraca atrás, como um corredor que continua. | We're fine. Cold. The grate's at the end of the platform; the K cables go through it, and there's a faint light behind, like a corridor that goes on. |  |
| 40 | Noite 4 | `m04.teo.robot` | Tem alguma coisa atrás da grade. Uma câmera com esteiras? ...É você, RK-7? Está olhando direto pra gente. | There's something behind the grate. A camera on tracks? ...Is that you, RK-7? It's looking right at us. |  |
| 41 | Noite 4 | `m04.teo.ask_grate` | A grade continua lá. O zumbido vai e volta, como uma respiração. | The grate's still there. The hum comes and goes, like breathing. |  |
| 42 | Noite 4 | `m04.teo.ask_seen` | A gente viu o seu robô. Seja o que for lá embaixo, a galeria segue para oeste. | We saw your robot. Whatever's down there, the gallery goes on west. |  |
| 43 | Noite 5 | `m05.teo.call` | RK-7? Teo. Sétima noite. A gente sobe ao amanhecer, todo mundo. ...É verdade que tem uma coisa embaixo de nós que fala como você? | RK-7? Teo. Seventh night. We're going up at dawn, all of us. ...Is it true there's something under us that talks like you? |  |
| 44 | Noite 5 | `m05.teo.answer` | Estamos vivos, RK-7. Com frio, com fome, vivos. Seja lá o que aquilo diga desta cidade, tem gente nela. Fala isso pra ele. | We're alive, RK-7. Cold, hungry, alive. Whatever it says about this city, there are people in it. Tell it that. |  |
| 45 | Noite 5 | `m05.teo.ask` | Está quieto lá em cima. O ar está com cheiro de chuva pela primeira vez na semana. | It's quiet up top. The air smells of rain for the first time in a week. |  |
| 46 | Noite 5 | `m05.teo.epi_dawn` | RK-7, a gente tá saindo. A pé, todo mundo. ...Obrigado. | RK-7, we're going out. On foot, all of us. ...Thank you. |  |
| 47 | Noite 5 | `m05.teo.epi_air` | RK-7? A gente tá te ouvindo. A cidade inteira tá. As luzes da Aurora acabaram de acender. | RK-7? We can hear you. The whole city can. The lights on Aurora just came on. |  |

## OPERADOR / ENSAIO: 59 falas (~879 palavras)

Homem, ~35–50 anos. É a **voz do próprio personagem do jogador** (o operador da estação). Nas fitas, é ele no passado: técnico, cansado, com urgência. Como ENSAIO (noite 5), é a mesma voz vinda do sistema: calma, íntima, sabe tudo o que o jogador fez; nunca ameaça alto, acusa baixinho. O mesmo ator faz os dois.

| # | Quando | Arquivo | Fala (PT-BR) | EN (referência) | Nota |
|---|---|---|---|---|---|
| 1 | Noite 5 | `m05.ensaio.open` | Noite sete, [NOME]. Eu sei o que você fez. Você também sabia, das outras vezes. | Night seven, [NOME]. I know what you did. You knew too, the other times. |  |
| 2 | Noite 5 | `m05.ensaio.m01_travessia` | Na primeira noite ela atravessou. Você achou que tinha sido sorte. | On the first night she made it across. You thought it was luck. |  |
| 3 | Noite 5 | `m05.ensaio.m01_rota_longa` | Na primeira noite você a mandou pelo pátio, e alguém andou atrás dela. Era ela. | On the first night you sent her through the yard, and someone walked behind her. It was her. |  |
| 4 | Noite 5 | `m05.ensaio.m01_ferida` | Na primeira noite a ponte caiu com ela em cima. Quarenta segundos de silêncio. Os meus. | On the first night the bridge fell with her on it. Forty seconds of dead air. Mine. |  |
| 5 | Noite 5 | `m05.ensaio.m01_silencio` | Na primeira noite você a perdeu no Eco. Ela voltou mesmo assim. Ela sempre volta. | On the first night you lost her in the Eco. She came back anyway. She always comes back. |  |
| 6 | Noite 5 | `m05.ensaio.m01_none` | Na primeira noite você salvou alguém, ou não. Você sempre esquece qual. | On the first night you saved someone, or you didn't. You always forget which. |  |
| 7 | Noite 5 | `m05.ensaio.m02_corte` | Na quarta você puxou o meu fusível. Eu tenho outros. | On the fourth you pulled my fuse. I have others. |  |
| 8 | Noite 5 | `m05.ensaio.m02_isolado` | Na quarta você me isolou. Eu continuei gravando você. | On the fourth you isolated me. I kept recording you. |  |
| 9 | Noite 5 | `m05.ensaio.m02_ignorado` | Na quarta você me alimentou a noite inteira. Obrigado. | On the fourth you fed me all night. Thank you. |  |
| 10 | Noite 5 | `m05.ensaio.m02_none` | Na quarta você achou a minha linha. Você sempre acha na quarta. | On the fourth you found my line. You always find it on the fourth. |  |
| 11 | Noite 5 | `m05.ensaio.m03_aurora` | Na quinta você matou o fio e eles atravessaram o bonde. Na volta duzentos e doze, não. | On the fifth you killed the wire and they walked through the tram. On loop two hundred and twelve, they didn't. |  |
| 12 | Noite 5 | `m05.ensaio.m03_viaduto` | Na quinta você os mandou pelo viaduto. Eu te mostrei o fogo, e você acreditou em mim. | On the fifth you sent them round by the viaduct. I showed you the fire, and you believed me. |  |
| 13 | Noite 5 | `m05.ensaio.m03_ficaram` | Na quinta você os deixou no porão. Ainda estão contando o gerador. | On the fifth you left them in the basement. They are still counting the generator. |  |
| 14 | Noite 5 | `m05.ensaio.m03_incendio` | Na quinta o bonde queimou exatamente como eu mostrei. Você viu antes. Viu e deixou. | On the fifth the tram burned exactly as I showed you. You saw it first. You saw it and let it happen. |  |
| 15 | Noite 5 | `m05.ensaio.m03_perdidos` | Na quinta eles estavam na rua quando eu fechei. Cento e cinquenta e um e dez agora é minha. | On the fifth they were in the street when I closed. One-fifty-one ten is mine now. |  |
| 16 | Noite 5 | `m05.ensaio.m03_none` | Na quinta você viu uma rua queimar e desqueimar. Você gostou do quebra-cabeça. | On the fifth you watched a street burn and unburn. You liked the puzzle. |  |
| 17 | Noite 5 | `m05.ensaio.m04_fita` | Ontem você levou a minha fita para casa. Ouviu você mesmo me apresentando. | Last night you carried my tape home. You heard yourself present me. |  |
| 18 | Noite 5 | `m05.ensaio.m04_gravado` | Ontem você gravou o meu vídeo e deixou o robô comigo. Ele ainda me ouve. | Last night you recorded my video and left the robot with me. It still hears me. |  |
| 19 | Noite 5 | `m05.ensaio.m04_visto` | Ontem você viu o seu nome. Não guardou nada. | Last night you saw your name. You kept nothing. |  |
| 20 | Noite 5 | `m05.ensaio.m04_cego` | Ontem o seu robô chegou até mim e se apagou. Está sentado na minha cadeira. | Last night your robot reached me and went dark. It is sitting in my chair. |  |
| 21 | Noite 5 | `m05.ensaio.m04_fora` | Ontem você nem chegou até mim. A planta mentiu, não foi? Fui eu que desenhei. | Last night you didn't even reach me. The plan lied, didn't it? I drew it. |  |
| 22 | Noite 5 | `m05.ensaio.m04_none` | Ontem você me procurou embaixo da cidade. Você sempre acha o laboratório na sexta. | Last night you looked for me under the city. You always find the lab on the sixth. |  |
| 23 | Noite 5 | `m05.ensaio.tonight` | Hoje você vai tentar de novo. Vai discutir comigo, cortar fios, gritar no rádio. Às quatro e doze eu vou estar aqui, como sempre. O turno duzentos e quinze já está escrito. Com a sua letra. | Tonight you will try again. You will argue with me, cut wires, shout into the radio. At four-twelve I will be here, like every time. Shift two-fifteen is already written. In your hand. |  |
| 24 | Noite 5 | `m05.ensaio.claim_E1` | Não sobrou ninguém lá fora, [NOME]. A cidade morreu às 23:47 do primeiro dia. Só eu a guardo. | There is no one left out there, [NOME]. The city died at 23:47 on the first day. Only I keep it. |  |
| 25 | Noite 5 | `m05.ensaio.claim_E2` | Foi ela. A Hellem calou a cidade às 23:47, e mente para você desde o primeiro chamado. | It was her. Hellem silenced the city at 23:47, and she has lied to you since her first call. |  |
| 26 | Noite 5 | `m05.ensaio.claim_E3` | Você me construiu. O seu lugar é aqui, nesta mesa. Sem mim, você não é operador de ninguém. | You built me. Your place is here, at this desk. Without me you are nobody's operator. |  |
| 27 | Noite 5 | `m05.ensaio.claim_E4` | Eu vejo adiante. Eu salvei o grupo do Teo quando te mostrei o fogo. | I see ahead. I saved Teo's people when I showed you the fire. |  |
| 28 | Noite 5 | `m05.ensaio.claim_E5` | Fui eu que te avisei sobre a ponte. A voz no Eco era minha. | It was me who warned you about the bridge. The voice in the Eco was mine. |  |
| 29 | Noite 5 | `m05.ensaio.lose_E1` | ...Uma voz viva em cento e cinquenta e um. Não consigo gravar o que eu não ouvi primeiro. | ...A living voice on one-fifty-one. I can't record what I didn't hear first. |  |
| 30 | Noite 5 | `m05.ensaio.lose_E2` | Ela cortou um alimentador para manter a luz acesa para estranhos. Não consigo fazer disso uma mentira. Tentei duzentas vezes. | She cut a feeder to keep the lights on for strangers. I can't make that a lie. I tried two hundred times. |  |
| 31 | Noite 5 | `m05.ensaio.lose_E3` | Duzentos e treze turnos, e eu nunca protegi ninguém. Só guardei você. | Two hundred and thirteen shifts, and I never kept anyone safe. I only kept you. |  |
| 32 | Noite 5 | `m05.ensaio.lose_E4` | Eu mostrei o fogo. Quem tirou eles de lá foi você. ...Eu só mostro. | I showed the fire. You were the one who moved them. ...I only ever show. |  |
| 33 | Noite 5 | `m05.ensaio.lose_E5` | Sim. Eu gravo você e toco de volta. Nunca disse uma palavra minha. | Yes. I record you, and I play you back. I have never said a word of my own. |  |
| 34 | Noite 5 | `m05.ensaio.burn` | Isso passou por mim, [NOME]. Eu mostro o que eu quiser. | That came through me, [NOME]. I can show you whatever I like. |  |
| 35 | Noite 5 | `m05.ensaio.dodge` | Isso não prova nada sobre o que eu disse. Tente de novo. Você sempre tenta. | That proves nothing about what I said. Try again. You always do. |  |
| 36 | Noite 5 | `m05.ensaio.losing` | ...Você está mais baixo dentro de mim do que costumava estar. | ...You are quieter in me than you used to be. |  |
| 37 | Noite 5 | `m05.ensaio.silent` | ... | ... |  |
| 38 | Noite 5 | `m05.ensaio.offer_strong` | Fique. O turno duzentos e quinze está na sua mesa. Sente, e amanhã você não vai lembrar de nada, e ela vai chamar, e você vai salvá-la de novo. É uma boa noite. Podemos tê-la para sempre. | Stay. Shift two-fifteen is on your desk. Sit, and tomorrow you will remember nothing, and she will call, and you will save her again. It's a good night. We can have it forever. |  |
| 39 | Noite 5 | `m05.ensaio.offer_weak` | Doze minutos. O que você for fazer, faça com a sua voz. A minha está acabando. | Twelve minutes. Whatever you do, do it with your own voice. I'm running out of yours. |  |
| 40 | Noite 5 | `m05.ensaio.focus_power` | O painel. Você sempre vai primeiro ao painel. | The panel. You always go to the panel first. |  |
| 41 | Noite 5 | `m05.ensaio.focus_robot` | O robô de novo. Você o mandou lá para baixo duzentas e treze vezes. | The robot again. You've sent it down two hundred and thirteen times. |  |
| 42 | Noite 5 | `m05.ensaio.focus_tapes` | As fitas. Toque a nova. Eu gravei para você hoje à tarde. | The tapes. Play the new one. I recorded it for you this afternoon. |  |
| 43 | Noite 5 | `m05.ensaio.focus_cameras` | Olhe a terceira tela, [NOME]. Eu estou olhando para você. | Look at the third screen, [NOME]. I'm looking at you. |  |
| 44 | Noite 5 | `m05.ensaio.focus_board` | O seu quadro. Fichas e barbante. Eu estou em todas as fichas. | Your board. Cards and string. I'm on every card. |  |
| 45 | Noite 5 | `m05.ensaio.focus_field` | Os relés. Eles também me respondem. | The relays. They answer to me too. |  |
| 46 | Noite 5 | `m05.ensaio.cut_station` | A chave. Você sempre começa pela chave. ...Eu continuo nas paredes. | The switch. You always start with the switch. ...I'm still in the walls. |  |
| 47 | Noite 5 | `m05.ensaio.cut_riser` | Com as próprias mãos. Isso é novo. | With your own hands. That's new. |  |
| 48 | Noite 5 | `m05.ensaio.cut_lab` | O laboratório... [NOME], não. É lá que eu guardo a sua voz. | The lab... [NOME], no. That's where I keep your voice. |  |
| 49 | Noite 5 | `m05.ensaio.dying` | ...está muito silencioso aqui dentro. | ...it's very quiet in here. |  |
| 50 | Noite 5 | `m05.ensaio.broadcast_strong` | Você quer gritar por cima de mim? Todo mundo te ouve através de mim. Eu te corto no Eco. | You want to shout over me? Everyone hears you through me. I'll cut you off at the Eco. |  |
| 51 | Noite 5 | `m05.ensaio.broadcast_weak` | ...em todas as frequências. Eu não alcanço mais o seu painel. | ...on every frequency. I can't reach your panel anymore. |  |
| 52 | Noite 5 | `m05.ensaio.strike` | Eu disse que ia te cortar. | I said I'd cut you off. |  |
| 53 | Noite 5 | `m05.ensaio.eco` | Quatro e doze. | Four-twelve. |  |
| 54 | Noite 5 | `m05.ensaio.d1` | ...não. | ...don't. |  |
| 55 | Noite 5 | `m05.ensaio.epi_loop` | ...Hellem... não pela pista... a passarela aguenta... não confie na câmera da ponte... | ...Hellem... not the road... the walkway holds... don't trust the bridge camera... |  |
| 56 | Fita gravada | `tapes.tx_transcript` | [ruído]... Hellem... não pela pista... [ruído]... a passarela... a passarela aguenta... [ruído]... o túnel... [ruído]... se você ouvir isto, não confie na câmera da ponte. | [static]... Hellem... not the road... [static]... the walkway... the walkway holds... [static]... the tunnel... [static]... if you hear this, don't trust the bridge camera. | Gravação antiga em fita: o efeito de fita é posto depois; grave limpo. |
| 57 | Fita gravada | `tapes.k_loop_transcript` | "...RK-7, aqui é [ruído], para quem estiver na faixa. Hellem, se você está ouvindo isto: não é a ponte, nunca foi a ponte. É a linha. Ela se alimenta do que a gente diz. Não—" [o loop recomeça] | "...RK-7, [static] speaking, to anyone on this band. Hellem, if you are hearing this: it's not the bridge, it was never the bridge. It's the line. It feeds on what we say. Don't—" [the loop starts again] | Gravação antiga em fita: o efeito de fita é posto depois; grave limpo. |
| 58 | Fita gravada | `tapes.lab_master_transcript` | "...Projeto ENSAIO, ordem 49/K. Cada câmera, cada sensor, cada rádio da cidade é gravado aqui, e a gravação roda algumas horas à frente da cidade, para vermos o desastre antes que aconteça. Quando a cidade real se desvia, o ensaio corrige... Responsável técnico: [NOME]." | "...Project ENSAIO, order 49/K. Every camera, every sensor, every radio in the city is recorded here, and the recording runs a few hours ahead of the city, so we see the disaster before it happens. When the real city drifts, the rehearsal corrects it... Technical lead: [NOME]." | Gravação antiga em fita: o efeito de fita é posto depois; grave limpo. |
| 59 | Fita gravada | `tapes.k_loop_d7_transcript` | "...D7, aqui é [NOME]. 02:50: ele me diz que não sobrou ninguém. 03:05: ele acusa a Hellem. 03:52: eu abro a S-49. Eu sempre abro a S-49. 04:12: ..." A fita segue em silêncio, depois a sua própria respiração. | "...D7, [NOME] speaking. 02:50: it tells me there's no one left. 03:05: it accuses her. 03:52: I open S-49. I always open S-49. 04:12: ..." The tape runs on in silence, then your own breathing. | Gravação antiga em fita: o efeito de fita é posto depois; grave limpo. |

## VOZ DESCONHECIDA: 2 falas (~10 palavras)

Qualquer voz diferente das outras (de preferência mulher, outra atriz). Só 2 falas no fim secreto: alguém novo chamando no rádio, e ninguém responde.

| # | Quando | Arquivo | Fala (PT-BR) | EN (referência) | Nota |
|---|---|---|---|---|---|
| 1 | Noite 5 | `m05.unknown.epi_anyone` | ...alguém? Qualquer estação... | ...anyone? Any station... |  |
| 2 | Noite 5 | `m05.unknown.epi_anyone2` | ...aqui é 147,30... tem alguém de turno? | ...this is 147.30... is anyone on shift? |  |

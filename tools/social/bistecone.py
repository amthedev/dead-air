#!/usr/bin/env python3
"""TikTok / Reels "Marca o Bistecone" (Allan, 19/10: convencer todo mundo a marcar o streamer
Bistecone, ou outro streamer de jogos; mais engraçado, misturado com terror, e quem marca sente que
faz parte do projeto). Same cut as cam_mente.py (it reuses its shots, captions and mix): the
radio's own idea carries the call, every tag is "um sinal no rádio", and the end card's signal
bar fills up while he asks for it.

    uv run --with pillow python3 tools/social/bistecone.py   # ~/Downloads/DEAD_AIR_tiktok_bistecone.mp4
"""
import os

import cam_mente as cm

DL = cm.DL
cm.VOICE_DIR = os.path.join(DL, "DEAD_AIR_voz_bistecone")
cm.OUT = os.path.join(DL, "DEAD_AIR_tiktok_bistecone.mp4")
cm.TMP = "/private/tmp/claude-501/social_bistecone"
clip = lambda name: os.path.join(DL, name + ".mp4")
SUSTO = "/Users/allanmatheus/jogo-play/dev/out/gameplay/susto.avi"
SOCO = "/Users/allanmatheus/jogo-play/dev/out/gameplay/soco.avi"
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sfx") + "/"

cm.LINES = [
    {"say": "Mano, eu fiz um jogo de terror sozinho... e o *Bistecone* ainda nem sabe que ele existe.",
     "shots": [(cm.STORY, 0.6, 1.0, 0.5, "push")]},
    {"say": "E eu preciso de *você* pra isso mudar.", "hit": True,
     "shots": [(clip("01_cadeira"), 9.0, 1.0, 0.62, "punch")]},
    {"say": "O jogo é assim: eu sou o último cara num rádio, numa cidade que *ficou muda.*",
     "shots": [(clip("23_no_ar"), 1.0, 0.5, 0.5, "push-fit"), (cm.STORY, 35.0, 0.5, 0.5, "push")]},
    {"say": "Tem uma mulher lá fora que depende de mim pra sobreviver...",
     "shots": [(clip("22_porta_k49"), 6.0, 1.0, 0.45, "push")]},
    {"say": "...e ela tá lá, *tomando um cafezinho.*", "hit": True,
     "shots": [(clip("21_hellem"), 5.6, 1.0, 0.42, "punch")]},
    {"say": "Tem robô, tem *fogo*...",
     "shots": [(clip("10_robo"), 3.0, 0.45, 0.5, "push"), (clip("04_fogo"), 4.6, 0.55, 0.42, "shake")]},
    {"say": "...e tem *isso* aqui.",
     "shots": [(clip("03_corredor"), 7.6, 1.0, 0.5, "push")]},
    # The jump scare (Allan, 19/10: the old one "não me deu nenhum susto"): recorded for this cut
    # (dev/gameplay.gd --clip=susto). Her at the corridor's end in the beam; the beam dies; back on,
    # no one; he turns round: her face, a hand away. 1.8 + 0.7 + 0.8 + 1.3 s.
    # Then the punch line (Allan, 19/10): she lays him out with an uppercut, and over her shoulder he
    # goes down like a sack of potatoes (dev/gameplay.gd --clip=soco: the hit lands at 1.23 s, he
    # is on the floor at about 3.18 s). 0.53 + 3.1 s more.
    {"say": "", "scare": True, "seconds": 8.23, "hit_at": 3.8,
     "shots": [(SUSTO, 2.9, 1.8 / 8.23, 0.45, "push"), (SUSTO, 5.8, 0.7 / 8.23, 0.45, "push"),
               (SUSTO, 7.4, 0.8 / 8.23, 0.45, "push"), (SUSTO, 9.35, 1.3 / 8.23, 0.46, "reveal@0.5"),
               (SOCO, 0.9, 0.53 / 8.23, 0.5, "reveal@0.33"), (SOCO, 1.45, 3.1 / 8.23, 0.42, "push")],
     "sfx": [(4.93, SFX + "punch.wav", 2.2), (6.86, SFX + "thud.wav", 1.6), (6.95, SFX + "boing.wav", 0.9)]},
    {"say": "Agora imagina o *Bistecone* tomando esse susto *ao vivo.*",
     "shots": [(clip("07_olho"), 3.0, 1.0, 0.5, "punch")]},
    {"say": "Então a missão é sua: *marca o Bistecone* aqui nos comentários.", "hit": True,
     "shots": [(clip("23_no_ar"), 4.0, 1.0, 0.5, "punch-fit")]},
    {"say": "Cada marcação é um *sinal no rádio.* Quanto mais sinal, mais perto ele chega.",
     "shots": [(clip("11_anomalia"), 3.0, 0.5, 0.5, "push"), (clip("13_fita"), 2.0, 0.5, 0.5, "push")]},
    {"say": "E se ele não vier, marca *outro streamer* que você quer ver passando vergonha no terror.",
     "shots": [(clip("12_quadro"), 6.0, 0.5, 0.45, "push"), (clip("02_apagao"), 8.0, 0.5, 0.46, "push")]},
    {"say": "Se ele jogar, foi *você* que trouxe ele. Dead Air, demo no perfil.",
     "end": True, "shots": []},
]


def signal_png(level, path):
    """The radio's signal bar at the bottom of the end card: `level` of 5 bars lit."""
    from PIL import Image, ImageDraw, ImageFont
    img = Image.new("RGBA", (cm.W, cm.H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    font = ImageFont.truetype(cm.FONT, 64)
    label = f"SINAL {level * 20}%"
    tw = d.textlength(label, font=font)
    d.text(((cm.W - tw) / 2, cm.H * 0.655), label, font=font, fill=(248, 225, 74) if level == 5 else (255, 255, 255),
           stroke_width=5, stroke_fill=(0, 0, 0))
    bw, gap, base = 70, 22, cm.H * 0.79
    x0 = (cm.W - (5 * bw + 4 * gap)) / 2
    for i in range(5):
        h = 50 + i * 30
        x = x0 + i * (bw + gap)
        lit = i < level
        d.rectangle([x, base - h, x + bw, base], fill=(248, 225, 74, 255) if lit else (40, 40, 40, 200),
                    outline=(0, 0, 0), width=5)
    img.save(path)


def end_card(seconds, out):
    """The call: tag him (or another streamer) while the signal bar climbs to full, the logo last."""
    src = clip("23_no_ar")
    rows = [(0.0, [([("MARCA", False), ("O", False)], 120, 0.12), ([("BISTECONE", True)], 170, 0.18)]),
            (0.5, [([("OU", False), ("O", False), ("STREAMER", False), ("QUE", False), ("VOCÊ", False), ("QUER", False),
                     ("VER", False), ("SOFRENDO", True)], 72, 0.31)]),
            (max(0.0, seconds - 2.2), [([("DEAD", False), ("AIR", False)], 120, 0.86), ([("DEMO", True), ("NO", True), ("PERFIL", True)], 64, 0.925)])]
    frames = int(seconds * cm.FPS)
    inputs = ["-ss", "2", "-t", f"{seconds:.3f}", "-i", src]
    chain = [f"[0:v]{cm.frame(0.5)}zoompan=z='1.1+0.06*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s={cm.W}x{cm.H}:fps={cm.FPS},"
             f"boxblur=10:2,eq=brightness=-0.25:saturation=0.8[b0]"]
    k = 0
    for at, r in rows:
        png = os.path.join(cm.TMP, f"end_{k}.png")
        cm.text_png(r, png)
        inputs += ["-i", png]
        chain.append(f"[b{k}][{k + 1}:v]overlay=0:0:enable='gte(t,{at:.2f})'[b{k + 1}]")
        k += 1
    step = max(0.3, (seconds - 2.6) / 5)   # (the bars climb while he talks, full before the logo)
    for level in range(1, 6):
        png = os.path.join(cm.TMP, f"signal_{level}.png")
        signal_png(level, png)
        inputs += ["-i", png]
        a, b = 0.6 + (level - 1) * step, (0.6 + level * step) if level < 5 else 999
        chain.append(f"[b{k}][{k + 1}:v]overlay=0:0:enable='between(t,{a:.2f},{b:.2f})'[b{k + 1}]")
        k += 1
    chain.append(f"[b{k}]format=yuv420p[v]")
    cm.run(inputs + ["-filter_complex", ";".join(chain), "-map", "[v]", "-map", "0:a", "-af", "aresample=48000,aformat=channel_layouts=stereo,volume=0.25",
                     "-r", str(cm.FPS), "-t", f"{seconds:.3f}", "-c:v", "libx264", "-preset", "veryfast", "-crf", "18",
                     "-fps_mode", "cfr", "-video_track_timescale", "15360", "-c:a", "aac", out])


cm.end_card = end_card

if __name__ == "__main__":
    cm.main()

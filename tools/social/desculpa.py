#!/usr/bin/env python3
"""TikTok / Reels "Agora não tem desculpa" (Allan, 20/10): the free first chapter announced as a sketch.
Short and fast for a full watch: he shouts "chega de desculpa", then each excuse in a whiny voice
("ain, é caro...") is shot down by a gag recorded in the game (the radio lit "CAPÍTULO 1 GRÁTIS", the
robot braver than you, nobody shuts a door on a bear here, Hellem turning her back). Ends asking for
the viewer's excuse in the comments, which loops back to the opening shout. Sound effects from the
local Stable Audio (~/ai/out/sfx/tt_*).

    uv run --with pillow python3 tools/social/desculpa.py   # ~/Downloads/DEAD_AIR_tiktok_desculpa.mp4
"""
import os

import cam_mente as cm

DL = cm.DL
cm.VOICE_DIR = os.path.join(DL, "DEAD_AIR_voz_desculpa")
cm.OUT = os.path.join(DL, "DEAD_AIR_tiktok_desculpa.mp4")
cm.TMP = "/private/tmp/claude-501/social_desculpa"
G = lambda name: os.path.join(DL, "DEAD_AIR_gameplay", name + ".mp4")
HERE = os.path.dirname(os.path.abspath(__file__)) + "/sfx/"
AI = os.path.expanduser("~/ai/out/sfx/")
GRILO, SCRATCH, WHOOSH, BOOM, REGISTER, BONK = (HERE + "grilo.wav", AI + "tt_scratch_0.wav", AI + "tt_whoosh_0.wav",
                                               AI + "tt_boom_0.wav", AI + "tt_register_0.wav", AI + "tt_bonk_0.wav")

cm.LINES = [
    {"say": "*CHEGA* DE DESCULPA!", "hit": True,
     "shots": [(G("33_robo_parede"), 1.5, 1.0, 0.5, "shake")], "sfx": [(0.0, BOOM, 1.0)]},
    {"say": "\"Ain, é *caro*...\"",
     "shots": [(G("31_vendas"), 2.5, 1.0, 0.53, "push")], "sfx": [(0.0, WHOOSH, 0.7)]},
    {"say": "Agora é *DE GRAÇA!*", "hit": True,
     "shots": [(G("34_gratis"), 0.5, 1.0, 0.5, "push")], "sfx": [(0.0, SCRATCH, 0.8), (0.35, REGISTER, 0.9)]},
    {"say": "\"Ain, tenho *medo*...\"",
     "shots": [(G("33_robo_parede"), 0.2, 1.0, 0.5, "push")], "sfx": [(0.0, WHOOSH, 0.7)]},
    {"say": "O *robô* tem mais coragem que você!",
     "shots": [(G("33_robo_parede"), 0.9, 1.0, 0.5, "shake")], "sfx": [(0.0, SCRATCH, 0.7), (0.9, BONK, 0.9)]},
    {"say": "\"Ain, é igual *FNAF*...\"",
     "shots": [(G("30_porta"), 0.4, 1.0, 0.5, "push")], "sfx": [(0.0, WHOOSH, 0.7)]},
    {"say": "Ninguém aqui fecha porta pra *urso*, mano!",
     "shots": [(G("30_porta"), 3.0, 1.0, 0.5, "punch")], "sfx": [(0.0, SCRATCH, 0.7), (0.6, GRILO, 0.5)]},
    {"say": "\"Ain, não tenho *tempo*...\"",
     "shots": [(G("32_desistiu"), 0.3, 1.0, 0.5, "push")], "sfx": [(0.0, WHOOSH, 0.7)]},
    {"say": "É só o *primeiro capítulo!* Até ela já *cansou* de você!", "hit": True,
     "shots": [(G("32_desistiu"), 2.4, 1.0, 0.5, "punch")], "sfx": [(0.0, SCRATCH, 0.7)]},
    {"say": "*Capítulo 1 grátis.* Gostou? Aí paga o resto.",
     "shots": [(G("34_gratis"), 2.0, 1.0, 0.5, "push")], "sfx": [(0.0, REGISTER, 0.6)]},
    {"say": "Qual vai ser a sua *desculpa* agora? *Comenta!*", "end": True, "shots": []},
]


def end_card(seconds, out):
    """The question the comments answer, over the green sign; the name and where to get it."""
    src = G("34_gratis")
    rows = [(0.0, [([("QUAL", False), ("A", False), ("SUA", False)], 100, 0.13), ([("DESCULPA", True)], 150, 0.2), ([("AGORA?", False)], 100, 0.27)]),
            (0.5, [([("COMENTA", True), ("AÍ", True)], 76, 0.36)]),
            (max(0.0, seconds - 2.0), [([("DEAD", False), ("AIR", False)], 120, 0.86), ([("CAPÍTULO", True), ("1", True), ("GRÁTIS", True)], 60, 0.925)])]
    frames = int(seconds * cm.FPS)
    inputs = ["-ss", "1.0", "-t", f"{seconds:.3f}", "-i", src]
    chain = [f"[0:v]{cm.frame(0.53)}zoompan=z='1.1+0.06*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s={cm.W}x{cm.H}:fps={cm.FPS},"
             f"boxblur=14:3,eq=brightness=-0.45[b0]"]
    for k, (at, r) in enumerate(rows):
        png = os.path.join(cm.TMP, f"end_{k}.png")
        cm.text_png(r, png)
        inputs += ["-i", png]
        chain.append(f"[b{k}][{k + 1}:v]overlay=0:0:enable='gte(t,{at:.2f})'[b{k + 1}]")
    chain.append(f"[b{len(rows)}]format=yuv420p[v]")
    cm.run(inputs + ["-f", "lavfi", "-t", f"{seconds:.3f}", "-i", "anullsrc=r=48000:cl=stereo",
                     "-filter_complex", ";".join(chain), "-map", "[v]", "-map", f"{len(rows) + 1}:a",
                     "-r", str(cm.FPS), "-t", f"{seconds:.3f}", "-c:v", "libx264", "-preset", "veryfast", "-crf", "18",
                     "-fps_mode", "cfr", "-video_track_timescale", "15360", "-c:a", "aac", out])


cm.end_card = end_card

if __name__ == "__main__":
    cm.main()

#!/usr/bin/env python3
"""TikTok / Reels "Nem eu consigo passar" (Allan, 20/10: um vídeo que faça comentar, nem que seja
discórdia). He plays it irritated: the camera showed the tram on fire, he made her wait, there was
no fire; he made the game and can't beat it; "explica nos comentários". Whoever knows the trick
(the cameras show what hasn't happened yet) corrects him; whoever doesn't argues. Same cut as
bistecone.py (shots, scare + uppercut, mix from cam_mente.py).

    uv run --with pillow python3 tools/social/raiva.py   # ~/Downloads/DEAD_AIR_tiktok_raiva.mp4
"""
import os

import cam_mente as cm
import bistecone as bc

DL = cm.DL
cm.VOICE_DIR = os.path.join(DL, "DEAD_AIR_voz_raiva")
cm.OUT = os.path.join(DL, "DEAD_AIR_tiktok_raiva.mp4")
cm.TMP = "/private/tmp/claude-501/social_raiva"
clip = bc.clip
scare = [l for l in cm.LINES if l.get("scare")][0]

cm.LINES = [
    {"say": "Esse jogo tá *quebrado.* Eu fiz tudo certo e ela *morreu.*", "hit": True,
     "shots": [(clip("08_cam04_bonde"), 1.0, 1.0, 0.5, "punch")]},
    {"say": "A câmera mostrou o bonde *pegando fogo.*",
     "shots": [(clip("04_fogo"), 4.6, 1.0, 0.42, "shake")]},
    {"say": "Aí eu mandei ela *esperar*...",
     "shots": [(clip("21_hellem"), 5.6, 1.0, 0.42, "push")]},
    {"say": "...e o bonde tava *inteiro.* Nunca pegou fogo.", "hit": True,
     "shots": [(clip("08_cam04_bonde"), 5.5, 1.0, 0.5, "punch")]},
    {"say": "E o pior: fui *eu* que fiz esse jogo.", "hit": True,
     "shots": [(clip("01_cadeira"), 9.0, 1.0, 0.62, "punch")]},
    {"say": "Dois anos. Sozinho. E *nem eu* consigo passar.",
     "shots": [(clip("12_quadro"), 6.0, 0.5, 0.45, "push"), (clip("02_apagao"), 8.0, 0.5, 0.46, "push")]},
    scare,
    {"say": "Se você é tão bom, me explica *aqui nos comentários* o que eu fiz de errado.",
     "shots": [(clip("11_anomalia"), 3.0, 1.0, 0.5, "punch")]},
    {"say": "Dead Air. Link no perfil.", "end": True, "shots": []},
]

def end_card(seconds, out):
    """The bait: the question in big letters over the blurred radio, the logo last."""
    src = clip("23_no_ar")
    rows = [(0.0, [([("O", False), ("QUE", False), ("EU", False), ("FIZ", False)], 110, 0.14), ([("DE", True), ("ERRADO?", True)], 150, 0.21)]),
            (0.6, [([("EXPLICA", False), ("NOS", False), ("COMENTÁRIOS", True)], 70, 0.34)]),
            (max(0.0, seconds - 2.2), [([("DEAD", False), ("AIR", False)], 120, 0.86), ([("LINK", True), ("NO", True), ("PERFIL", True)], 64, 0.925)])]
    frames = int(seconds * cm.FPS)
    inputs = ["-ss", "2", "-t", f"{seconds:.3f}", "-i", src]
    chain = [f"[0:v]{cm.frame(0.5)}zoompan=z='1.1+0.06*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s={cm.W}x{cm.H}:fps={cm.FPS},"
             f"boxblur=10:2,eq=brightness=-0.25:saturation=0.8[b0]"]
    for k, (at, r) in enumerate(rows):
        png = os.path.join(cm.TMP, f"end_{k}.png")
        cm.text_png(r, png)
        inputs += ["-i", png]
        chain.append(f"[b{k}][{k + 1}:v]overlay=0:0:enable='gte(t,{at:.2f})'[b{k + 1}]")
    chain.append(f"[b{len(rows)}]format=yuv420p[v]")
    cm.run(inputs + ["-filter_complex", ";".join(chain), "-map", "[v]", "-map", "0:a", "-af", "aresample=48000,aformat=channel_layouts=stereo,volume=0.25",
                     "-r", str(cm.FPS), "-t", f"{seconds:.3f}", "-c:v", "libx264", "-preset", "veryfast", "-crf", "18",
                     "-fps_mode", "cfr", "-video_track_timescale", "15360", "-c:a", "aac", out])


cm.end_card = end_card

if __name__ == "__main__":
    cm.main()

#!/usr/bin/env python3
"""TikTok / Reels "Vendeu milhões. O meu vendeu zero." (Allan, 20/10: zero sales; something funny
that makes other games' fans fight and says ours is better, him angry and indignant, and still makes
people want to buy). New, plain beats recorded for it (dev/gameplay.gd: porta, vendas, desistiu,
robo_parede): a shut door and a cricket for "FNAF is a bear at a door"; the radio blinking
"VENDAS: 0"; Hellem turning her back on him; the robot driving into a wall. Same cut as cam_mente.py.

    uv run --with pillow python3 tools/social/vendeu_zero.py   # ~/Downloads/DEAD_AIR_tiktok_vendeu_zero.mp4
"""
import os

import cam_mente as cm

DL = cm.DL
cm.VOICE_DIR = os.path.join(DL, "DEAD_AIR_voz_vendeu_zero")
cm.OUT = os.path.join(DL, "DEAD_AIR_tiktok_vendeu_zero.mp4")
cm.TMP = "/private/tmp/claude-501/social_vendeu_zero"
G = lambda name: os.path.join(DL, "DEAD_AIR_gameplay", name + ".mp4")
clip = lambda name: os.path.join(DL, name + ".mp4")
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sfx") + "/"
GRILO = SFX + "grilo.wav"

cm.LINES = [
    {"say": "*FNAF!* Um urso parado numa porta! *MILHÕES* de cópias!",
     "shots": [(G("30_porta"), 0.4, 1.0, 0.5, "push")], "sfx": [(0.2, GRILO, 0.5)]},
    {"say": "*Poppy Playtime!* Um boneco de pelúcia! *MILHÕES!*",
     "shots": [(G("30_porta"), 3.0, 1.0, 0.5, "punch")], "sfx": [(0.2, GRILO, 0.5)]},
    {"say": "Eu fiquei *DOIS ANOS* sozinho fazendo esse jogo! A câmera *MENTE* pra você!",
     "shots": [(clip("15_cam02_patio"), 1.0, 0.5, 0.5, "push"), (clip("16_linha_tempo"), 1.5, 0.5, 0.5, "push")]},
    {"say": "Lancei. Tá pronto. Sabe quanto vendeu? *ZERO!* ZERO, mano!", "hit": True,
     "shots": [(G("31_vendas"), 0.5, 1.0, 0.53, "push")], "sfx": [(0.6, GRILO, 0.6)]},
    {"say": "Até a personagem do meu jogo *virou as costas* pra mim!",
     "shots": [(G("32_desistiu"), 2.3, 1.0, 0.5, "push")]},
    {"say": "O único que jogou foi o *robô*, e olha o que ele faz!",
     "shots": [(G("33_robo_parede"), 0.6, 1.0, 0.5, "push")]},
    {"say": "Então tá bom! O primeiro capítulo agora é *DE GRAÇA!* Qualquer um pode jogar!", "hit": True,
     "shots": [(G("32_desistiu"), 0.3, 1.0, 0.5, "punch")]},
    {"say": "É só um *pedaço*, tá? Gostou? Aí você paga o resto. Não gostou? *Não paga nada!*",
     "shots": [(G("33_robo_parede"), 4.0, 0.5, 0.5, "push"), (G("30_porta"), 5.0, 0.5, 0.5, "push")]},
    {"say": "E fã de FNAF que acha o meu *pior:* joga de graça e me *prova!* Comenta *\"pior\"* aí!", "hit": True,
     "shots": [(G("32_desistiu"), 7.0, 1.0, 0.5, "punch")]},
    {"say": "Dead Air. Capítulo 1 grátis. Link no perfil!", "end": True, "shots": []},
]


def end_card(seconds, out):
    """The bait and the price over the blinking "VENDAS: 0", the logo last."""
    src = G("31_vendas")
    rows = [(0.0, [([("CAPÍTULO", False), ("1", False)], 110, 0.13), ([("GRÁTIS", True)], 170, 0.21)]),
            (0.7, [([("GOSTOU?", False), ("O", False), ("RESTO:", False), ("R$", False), ("24,99", True)], 64, 0.34)]),
            (max(0.0, seconds - 2.2), [([("DEAD", False), ("AIR", False)], 120, 0.86), ([("LINK", True), ("NO", True), ("PERFIL", True)], 64, 0.925)])]
    frames = int(seconds * cm.FPS)
    inputs = ["-ss", "0.5", "-t", f"{seconds:.3f}", "-i", src]
    chain = [f"[0:v]{cm.frame(0.47)}zoompan=z='1.1+0.06*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s={cm.W}x{cm.H}:fps={cm.FPS},"
             f"boxblur=6:2,eq=brightness=-0.15[b0]"]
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

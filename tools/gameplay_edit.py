#!/usr/bin/env python3
"""The music edit of the gameplay cuts (Allan, 18/10: "como se estivesse editando no CapCut", for a
music track he adds himself). Each shot is cut from the cuts in ~/Downloads/DEAD_AIR_gameplay
(tools/gameplay_record.sh), graded the same way (a little contrast, a vignette, a fine grain), the
still screens given a slow push-in, and the shots joined by transitions chosen for each passage
(ffmpeg xfade: dissolves and blurs through the investigation, a slide into the robot's work, a pixel glitch
into the security cameras, a white flash from the empty chair into the fire, black before the scares).
The logo opens and closes it. Two sound versions: the game's own sound kept low under the music
(-24 LUFS), and none at all.

    python3 tools/gameplay_edit.py <logo.png> [edit|fala] [h|v|hv]   # writes DEAD_AIR_<plan>_{horizontal,vertical}[_sem_som].mp4
"""
import os, subprocess, sys

SRC = os.path.expanduser("~/Downloads")                      # the cuts (tools/gameplay_record.sh)
OUT = os.path.expanduser("~/Downloads/DEAD_AIR_gameplay")    # the finished edit (only it, Allan 19/10)
TMP = "/private/tmp/claude-501/gameplay_edit"
FF = "/opt/homebrew/bin/ffmpeg"
FPS = 60
GRADE = "eq=contrast=1.07:saturation=1.06:gamma=0.97,vignette=angle=PI/5,noise=alls=5:allf=t"

# (cut, start s, seconds, push-in) — then the transition INTO the next shot (xfade name, seconds)
SHOTS = [
    ("@logo", 0, 2.8, False),
    ("14_cam01_ponte", 1.0, 3.2, True),          # the cameras: the frozen bridge
    ("11_anomalia", 2.4, 3.6, False),            # CAM-03: someone on the Linha Norte
    ("12_quadro", 1.8, 3.6, True),               # the signal board: ANALYSE
    ("10_robo", 3.6, 4.0, False),                # the robot down the tunnel, night vision
    ("17_valvula", 4.0, 4.2, False),             # the jaws turn valve V-3
    ("21_hellem", 2.2, 4.2, False),              # Hellem, a sip
    ("07_olho", 2.4, 3.2, True),                 # CAM-03: someone in the radio room
    ("01_cadeira", 2.4, 7.8, False),             # the man at the radio; the light: the chair empty
    ("04_fogo", 1.0, 4.6, False),                # the breaker blows, the panel catches
    ("04_fogo", 13.8, 3.6, False),               # the extinguisher
    ("08_cam04_bonde", 0.9, 3.6, True),          # the tram burning on CAM-04
    ("22_porta_k49", 13.2, 4.4, False),          # Hellem cuts door K-49
    ("03_corredor", 4.6, 6.6, False),            # the corridor: far, then near; the light: no one
    ("20_lab", 2.0, 3.2, True),                  # the robot in lab 49/K
    ("05_ar", 7.0, 3.2, False),                  # no air
    ("06_eco", 1.8, 4.6, False),                 # 04:12, the Eco
    ("02_apagao", 4.0, 8.6, False),              # the blackout; him in the doorway; gone
    ("@logo", 0, 3.6, False),
]
TRANS = [
    ("fadeblack", 0.8), ("dissolve", 0.5), ("hblur", 0.4), ("fadeblack", 0.5), ("smoothleft", 0.5),
    ("dissolve", 0.6), ("fadeblack", 0.5), ("pixelize", 0.4), ("fadewhite", 0.25), ("dissolve", 0.3),
    ("fadeblack", 0.4), ("circleopen", 0.5), ("fadeblack", 0.6), ("hblur", 0.4), ("dissolve", 0.5),
    ("pixelize", 0.4), ("fadeblack", 0.5), ("fadeblack", 0.9),
]
assert len(TRANS) == len(SHOTS) - 1

# "fala": the same cuts timed to Allan's voice-over (the script he speaks over the vertical video):
# 0-5 s the hook ("this man... is my father": the man at once), 5-20 who he is (the station, the
# robot, Hellem), 20-30 his father (the man at the radio; the empty chair about 27 s), 30-48 his
# struggle (the fire, the tram, Hellem at door K-49), 48-62 the ask (the corridor: the man near
# about 50 s; the lab; the Eco), 62-74 the close (the blackout, the man in the doorway, the logo).
FALA_SHOTS = [
    ("02_apagao", 8.0, 2.6, False),              # him in the doorway, staring (cut as the light comes up)
    ("03_corredor", 8.55, 2.4, False),           # and at once near in the corridor
    ("14_cam01_ponte", 1.0, 3.4, True),          # the station's cameras
    ("11_anomalia", 2.4, 4.1, False),            # someone on the Linha Norte
    ("10_robo", 3.6, 4.2, False),                # the robot, night vision
    ("21_hellem", 2.2, 5.6, False),              # Hellem
    ("01_cadeira", 1.2, 10.0, False),            # the man at the radio; the light: empty (~27 s)
    ("04_fogo", 1.0, 4.8, False),                # the panel catches
    ("04_fogo", 13.8, 3.8, False),               # the extinguisher
    ("08_cam04_bonde", 0.9, 3.8, True),          # the tram burning
    ("22_porta_k49", 13.0, 7.2, False),          # Hellem cuts door K-49
    ("03_corredor", 6.4, 5.6, False),            # the corridor: the man near (~50 s); the light: no one
    ("20_lab", 2.0, 3.4, True),                  # the robot in the lab
    ("06_eco", 1.8, 6.2, False),                 # the Eco
    ("02_apagao", 4.0, 8.6, False),              # the blackout; him in the doorway; gone
    ("@logo", 0, 4.6, False),
]
FALA_TRANS = [
    ("fadeblack", 0.2), ("fadeblack", 0.4), ("dissolve", 0.4), ("smoothleft", 0.4), ("dissolve", 0.5),
    ("fadeblack", 0.5), ("fadewhite", 0.25), ("dissolve", 0.3), ("fadeblack", 0.4), ("circleopen", 0.5),
    ("fadeblack", 0.5), ("hblur", 0.4), ("pixelize", 0.4), ("fadeblack", 0.5), ("fadeblack", 0.9),
]
assert len(FALA_TRANS) == len(FALA_SHOTS) - 1
# "fala" again, cut to Allan's own takes (19/10: the lines one after the other, 0.4 s apart; his
# lines start at 0, 7.4, 18.5, 26.9, 34.5 and 43.5 s and end at 50 s): the man for "é o meu pai",
# the chair empty at the end of "continuar comigo", the man gone from the doorway on "Dead Air".
FALA_SHOTS = [
    ("14_cam01_ponte", 1.0, 2.6, True),          # "faz dois anos..."
    ("02_apagao", 8.0, 2.6, False),              # "...esse homem": him in the doorway
    ("03_corredor", 8.55, 2.7, False),           # "...é o meu pai": at once near
    ("11_anomalia", 2.4, 3.6, False),            # "meu nome é Allan..."
    ("10_robo", 3.6, 3.8, False),                # "...operador de uma estação"
    ("21_hellem", 2.2, 5.4, False),              # "...guiar uma mulher..."
    ("01_cadeira", 1.2, 8.4, False),             # "meu pai morreu...": the chair empty at ~26 s
    ("04_fogo", 1.0, 4.0, False),                # "preciso trabalhar..."
    ("04_fogo", 13.8, 3.6, False),               # "...cada hora nele"
    ("08_cam04_bonde", 0.9, 3.6, True),          # "lancei uma demo..."
    ("22_porta_k49", 13.2, 6.9, False),          # "...versão completa na Steam de graça"
    ("02_apagao", 3.8, 7.5, False),              # "me ajuda... Dead Air": gone on the last words
    ("@logo", 0, 3.6, False),
]
FALA_TRANS = [
    ("fadeblack", 0.3), ("fadeblack", 0.2), ("dissolve", 0.4), ("smoothleft", 0.4), ("dissolve", 0.4),
    ("fadeblack", 0.4), ("fadewhite", 0.25), ("dissolve", 0.3), ("fadeblack", 0.4), ("circleopen", 0.4),
    ("fadeblack", 0.4), ("fadeblack", 0.6),
]
assert len(FALA_TRANS) == len(FALA_SHOTS) - 1
PLANS = {"edit": (SHOTS, TRANS), "fala": (FALA_SHOTS, FALA_TRANS)}


def timeline(shots, trans):
    """Where each shot starts in the finished edit (s): its transition in begins there."""
    out, t_end = [0.0], shots[0][2]
    for k, (_, d) in enumerate(trans, start=1):
        off = t_end - d
        out.append(off)
        t_end = off + shots[k][2]
    return out, t_end


def run(args):
    subprocess.run([FF, "-loglevel", "error", "-y"] + args, check=True)


def shot(i, s, w, h, vertical, logo):
    cut, start, dur, push = s
    out = f"{TMP}/{'v' if vertical else 'h'}_{i:02d}.mp4"
    frames = int(round(dur * FPS))
    if cut == "@logo":
        lv = ("crop=iw*0.62:ih*0.62,scale=1080:-2:flags=lanczos,pad=1080:1920:(ow-iw)/2:(oh-ih)/2:black"
              if vertical else "scale=1920:1080:flags=lanczos")
        # (the logo breathes: a slow push from 100 to 104 %)
        vf = f"{lv},scale={w*2}:{h*2}:flags=lanczos,zoompan=z='1+0.04*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s={w}x{h}:fps={FPS},setsar=1,format=yuv420p"
        run(["-loop", "1", "-framerate", str(FPS), "-t", str(dur), "-i", logo, "-f", "lavfi", "-t", str(dur), "-i", "anullsrc=r=48000:cl=stereo",
             "-filter_complex", f"[0:v]{vf}[v]", "-map", "[v]", "-map", "1:a", "-t", str(dur),
             "-c:v", "libx264", "-preset", "medium", "-crf", "14", "-c:a", "aac", "-b:a", "192k", out])
        return out
    frame = "crop=608:1080:656:0,scale=1080:1920:flags=lanczos" if vertical else "scale=1920:1080:flags=lanczos"
    if push:   # a slow push-in (upscaled first, so the zoom does not step from pixel to pixel)
        frame += f",scale={w*2}:{h*2}:flags=lanczos,zoompan=z='1+0.06*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s={w}x{h}:fps={FPS}"
    vf = f"{frame},fps={FPS},setsar=1,{GRADE},format=yuv420p"
    run(["-ss", str(start), "-t", str(dur), "-i", f"{SRC}/{cut}.mp4", "-vf", vf,
         "-af", "aresample=48000,aformat=channel_layouts=stereo", "-t", str(dur),
         "-c:v", "libx264", "-preset", "medium", "-crf", "14", "-c:a", "aac", "-b:a", "192k", out])
    return out


def edit(logo, vertical, plan="edit"):
    SHOTS, TRANS = PLANS[plan]
    w, h = (1080, 1920) if vertical else (1920, 1080)
    name = "vertical" if vertical else "horizontal"
    files = [shot(i, s, w, h, vertical, logo) for i, s in enumerate(SHOTS)]
    args, vchain, achain = [], [], []
    for f in files:
        args += ["-i", f]
    # The chain: each transition starts where the running edit ends, less its own length.
    filt = []
    t_end = SHOTS[0][2]
    v_prev, a_prev = "0:v", "0:a"
    for k, (tr, d) in enumerate(TRANS, start=1):
        off = t_end - d
        vo, ao = f"v{k}", f"a{k}"
        filt.append(f"[{v_prev}][{k}:v]xfade=transition={tr}:duration={d}:offset={off:.3f}[{vo}]")
        filt.append(f"[{a_prev}][{k}:a]acrossfade=d={d}:c1=tri:c2=tri[{ao}]")
        v_prev, a_prev = vo, ao
        t_end = off + SHOTS[k][2]
    filt.append(f"[{a_prev}]loudnorm=I=-24:TP=-3:LRA=14,aresample=48000[aout]")
    out = f"{OUT}/DEAD_AIR_{plan}_{name}.mp4"
    run(args + ["-filter_complex", ";".join(filt), "-map", f"[{v_prev}]", "-map", "[aout]",
                "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p",
                "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", out])
    run(["-i", out, "-map", "0:v", "-c:v", "copy", "-an", "-movflags", "+faststart", f"{SRC}/DEAD_AIR_{plan}_{name}_sem_som.mp4"])
    for f in files:
        os.remove(f)
    print(f"== {out} {t_end:.1f}s")


if __name__ == "__main__":
    # gameplay_edit.py <logo.png> [edit|fala] [h|v|hv]
    logo = sys.argv[1]
    plan = sys.argv[2] if len(sys.argv) > 2 else "edit"
    which = sys.argv[3] if len(sys.argv) > 3 else "hv"
    os.makedirs(TMP, exist_ok=True)
    if "h" in which:
        edit(logo, False, plan)
    if "v" in which:
        edit(logo, True, plan)

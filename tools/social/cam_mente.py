#!/usr/bin/env python3
"""TikTok / Reels edit "A câmera mente" (Allan, 19/10: "roteiro pra persuadir a comprar... gameplay,
os momentos, eu falando... bem movimento pra prender a atenção... mais informal").

Vertical 1080x1920, 30 fps. Every shot moves (a slow push-in, a shake on the hits), cuts every 1.5-3 s,
big captions in short blocks, the game's own sound low under the voice, a sub-boom on each hit.
The voice is Allan's, recorded with tools/voz into VOICE_DIR (frase_01.wav ...); until it exists
each line's length is estimated from its words, so the cut can be seen before the voice is in.

    uv run --with pillow python3 tools/social/cam_mente.py      # writes ~/Downloads/DEAD_AIR_tiktok_camera_mente.mp4
"""
import os, re, subprocess

FF = "/opt/homebrew/bin/ffmpeg"
DL = os.path.expanduser("~/Downloads")
VOICE_DIR = os.path.join(DL, "DEAD_AIR_voz_tiktok")
OUT = os.path.join(DL, "DEAD_AIR_tiktok_camera_mente.mp4")
TMP = "/private/tmp/claude-501/social_cam_mente"
FONT = "/Users/allanmatheus/jogo-play/assets/fonts/BarlowCondensed-SemiBold.ttf"
STORY = os.path.join(DL, "DEAD_AIR_abertura_historia_noite1.mp4")
SCARE1 = "/Users/allanmatheus/jogo-play/dev/out/scare/n1.avi"
SCARE5 = "/Users/allanmatheus/jogo-play/dev/out/scare/n5.avi"
W, H, FPS = 1080, 1920, 30
SCREAM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sfx", "scream.wav")
SCARE_HIT = "/Users/allanmatheus/jogo-play/assets/audio/scare/scare_hit.wav"
GRADE = "eq=contrast=1.1:saturation=1.08:gamma=1.18:brightness=0.03,vignette=angle=PI/4.5,noise=alls=7:allf=t"

# Each line: what Allan says, and the shots under it (source, start s, share of the line, focus x 0..1,
# effect). Words between *stars* are drawn yellow. A line with "hit" ends on a sub-boom and a shake.
LINES = [
    {"say": "Mano, essa câmera tá mostrando uma ponte que *caiu faz três dias.*",
     "shots": [(STORY, 0.6, 1.0, 0.5, "push")]},
    {"say": "E tem uma mulher pedindo pra atravessar ela. *Agora.*", "hit": True,
     "shots": [(STORY, 16.2, 1.0, 0.45, "push")]},
    {"say": "Eu sou o último cara num rádio, numa cidade que *ficou muda.* Sou eu que falo pra ela por onde ir.",
     "shots": [(STORY, 35.0, 0.45, 0.5, "push"), (os.path.join(DL, "01_cadeira.mp4"), 9.0, 0.55, 0.62, "push")]},
    {"say": "Só que *as câmeras mentem.* Duas telas podem concordar e as duas tá erradas.",
     "shots": [(os.path.join(DL, "14_cam01_ponte.mp4"), 0.5, 0.45, 0.5, "push"), (os.path.join(DL, "12_quadro.mp4"), 1.2, 0.55, 0.42, "push")]},
    {"say": "Aí eu tenho um *robô* pra descer onde ninguém consegue respirar...",
     "shots": [(os.path.join(DL, "10_robo.mp4"), 3.0, 0.5, 0.5, "push"), (os.path.join(DL, "17_valvula.mp4"), 5.0, 0.5, 0.5, "push")]},
    {"say": "...um gerador que *pega fogo* se eu vacilar...", "hit": True,
     "shots": [(os.path.join(DL, "04_fogo.mp4"), 4.6, 0.55, 0.42, "shake"), (os.path.join(DL, "04_fogo.mp4"), 13.6, 0.45, 0.5, "shake")]},
    {"say": "...e um cara parado no fim do corredor que *até agora eu não sei explicar.*",
     "shots": [(os.path.join(DL, "03_corredor.mp4"), 7.0, 0.55, 0.5, "push"), (os.path.join(DL, "02_apagao.mp4"), 8.0, 0.45, 0.46, "push")]},
    {"say": "", "scare": True, "seconds": 1.05,
     "shots": [(SCARE5, 9.75, 1.0, 0.5, "scare")]},
    {"say": "*Dead Air.* A demo tá no link do perfil. Comprando agora, cê leva o jogo completo na Steam *de graça* quando lançar.",
     "end": True, "shots": []},
]


def run(args):
    r = subprocess.run([FF, "-loglevel", "error", "-y"] + args, capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit(r.stderr[-1500:])


def dur(path):
    out = subprocess.run(["/opt/homebrew/bin/ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                         capture_output=True, text=True).stdout.strip()
    return float(out) if out else 0.0


def take_path(i):
    """Allan's take of line i: the recorder numbers only the spoken lines (the scare has none)."""
    n = sum(1 for l in LINES[:i + 1] if l["say"])
    return os.path.join(VOICE_DIR, f"frase_{n:02d}.wav")


def line_seconds(i, line):
    if line.get("seconds"):
        return line["seconds"]
    take = take_path(i)
    if os.path.exists(take):
        return dur(take) + 0.35
    words = len(re.sub(r"[*.,]", "", line["say"]).split())
    return words / 2.9 + 0.5   # (a lively pace)


def caption_chunks(text, seconds):
    """The line in blocks of 2-4 words, each on screen for its share of the line. A word is
    (word, yellow): *starred* stretches stay yellow across blocks."""
    words, on = [], False
    for w in text.split():
        start = w.startswith("*")
        end = w.rstrip(".,!?").endswith("*") and (len(w.strip("*.,!?")) > 0)
        hl = on or start
        words.append((w.replace("*", ""), hl))
        on = (on or start) and not end
    chunks, cur = [], []
    for w in words:
        cur.append(w)
        if len(cur) >= 3 and (w[0].endswith((".", ",", "...")) or len(cur) >= 4):
            chunks.append(cur); cur = []
    if cur:
        chunks.append(cur)
    total = sum(len(" ".join(x for x, _ in c)) for c in chunks) or 1
    out, t = [], 0.0
    for c in chunks:
        d = seconds * len(" ".join(x for x, _ in c)) / total
        out.append((c, t, t + d)); t += d
    return out


def text_png(rows, path):
    """Transparent 1080x1920 PNG with rows of (words, size, y as a share of the height); each word
    white or yellow, thick black outline, wrapped to the safe width."""
    from PIL import Image, ImageDraw, ImageFont
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for words, size, y in rows:
        font = ImageFont.truetype(FONT, size)
        space = d.textlength(" ", font=font)
        lines, cur, width = [], [], 0.0
        for w, hl in words:
            tw = d.textlength(w.upper(), font=font)
            if cur and width + space + tw > W * 0.86:
                lines.append((cur, width)); cur, width = [], 0.0
            width += (space if cur else 0) + tw
            cur.append((w.upper(), hl, tw))
        if cur:
            lines.append((cur, width))
        yy = H * y
        for line, width in lines:
            x = (W - width) / 2
            for w, hl, tw in line:
                d.text((x, yy + size * 0.06), w, font=font, fill=(0, 0, 0, 150))   # (drop shadow)
                d.text((x, yy), w, font=font, fill=(248, 225, 74) if hl else (255, 255, 255),
                       stroke_width=max(4, size // 14), stroke_fill=(0, 0, 0))
                x += tw + space
            yy += size * 1.05
    img.save(path)


def caption(src, text, seconds, out, tag):
    """The line's captions over its shots: one PNG per block, each overlaid for its stretch, popping
    in with a short drop."""
    blocks = caption_chunks(text, seconds)
    inputs, chain, last = ["-i", src], [], "0:v"
    for k, (words, a, b) in enumerate(blocks):
        png = os.path.join(TMP, f"{tag}_c{k}.png")
        text_png([(words, 104, 0.60)], png)
        inputs += ["-i", png]
        y = f"if(lt(t-{a:.2f},0.08),-24*(1-(t-{a:.2f})/0.08),0)"   # (drops 24 px into place)
        chain.append(f"[{last}][{k + 1}:v]overlay=x=0:y='{y}':enable='between(t,{a:.2f},{b:.2f})'[o{k}]")
        last = f"o{k}"
    run(inputs + ["-filter_complex", ";".join(chain), "-map", f"[{last}]", "-map", "0:a?", "-r", str(FPS), "-fps_mode", "cfr", "-video_track_timescale", "15360", "-c:v", "libx264",
                  "-preset", "veryfast", "-crf", "18", "-c:a", "copy", out])


def frame(fx_x, fit=False):
    """The 16:9 source made upright 9:16 at its true proportions, before the moves. Cropped: a
    1080-wide slice of the frame, centred on fx_x (0..1 across the source). Fit ("-fit" on the
    effect): the whole frame across the middle over a blurred, dark fill of itself, for shots
    whose point is the whole picture (a wall of screens)."""
    crop = f"scale=-2:{H},crop={W}:{H}:x='min(max(iw*{fx_x}-{W // 2},0),iw-{W})':y=0"
    if not fit:
        return crop + ","
    return (f"split[fa][fb];[fb]{crop},boxblur=24:3,eq=brightness=-0.32:saturation=0.7[bg];"
            f"[fa]scale={W}:-2[fg];[bg][fg]overlay=0:(H-h)/2-{H // 14},setsar=1,")


def shot(src, start, seconds, fx_x, fx, out):
    """A shot cut vertical from its 16:9 source, always moving: a push-in, a shake, or the scare's snap."""
    frames = max(2, int(seconds * FPS))
    fit = fx.endswith("-fit")
    fx = fx.removesuffix("-fit")
    post = ""
    if fx.startswith("reveal@"):   # (the jump scare: still until R s, then a snap in, a shake that dies, the colours torn, a flash)
        r = float(fx.split("@")[1])
        rf = int(r * FPS)
        x = f"iw/2-(iw/zoom/2)+if(gte(on,{rf}),sin(on*2.9)*26*exp(-(on-{rf})/10),0)"
        y = f"ih/2-(ih/zoom/2)+if(gte(on,{rf}),cos(on*3.7)*20*exp(-(on-{rf})/10),0)"
        z = f"if(lt(on,{rf}),1.0,1.32+0.03*sin(on*1.3))"
        post = (f"rgbashift=rh=-22:bh=22:enable='between(t,{r:.2f},{r + 0.4:.2f})',"
                f"eq=brightness=0.45:contrast=1.4:enable='between(t,{r:.2f},{r + 0.07:.2f})',")
    elif fx == "punch":   # (a fast snap in on the cut, for the jokes and the calls to act)
        x = "iw/2-(iw/zoom/2)"
        y = "ih/2-(ih/zoom/2)"
        z = f"if(lt(on,5),1.0+0.06*on,1.3+0.06*on/{frames})"
    elif fx == "shake":
        x = "iw/2-(iw/zoom/2)+sin(on*1.7)*14"
        y = "ih/2-(ih/zoom/2)+cos(on*2.3)*12"
        z = f"1.06+0.08*on/{frames}"
    elif fx == "scare":
        x = "iw/2-(iw/zoom/2)"
        y = "ih*0.5-(ih/zoom/2)"
        z = f"if(lt(on,{int(0.6 * FPS)}),1.0+0.05*on/{int(0.6 * FPS)},1.25+0.1*on/{frames})"
    else:
        x = "iw/2-(iw/zoom/2)"
        y = "ih/2-(ih/zoom/2)"
        z = f"1.0+0.14*on/{frames}"
    # (the story recording is letterboxed with its subtitle in the bottom bar: both cut off first)
    pre = "crop=iw:ih*0.78:0:ih*0.11," if src == STORY else ""
    vf = f"{pre}{frame(fx_x, fit)}zoompan=z='{z}':x='{x}':y='{y}':d=1:s={W}x{H}:fps={FPS},{post}{GRADE},format=yuv420p"
    run(["-ss", f"{start}", "-t", f"{seconds:.3f}", "-i", src, "-vf", vf, "-r", str(FPS),
         "-af", "aresample=48000,aformat=channel_layouts=stereo,volume=0.45", "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-fps_mode", "cfr", "-video_track_timescale", "15360",
         "-c:a", "aac", "-b:a", "160k", "-shortest", out])
    if dur(out) < 0.2:   # (a source with no audio track: silence under it)
        run(["-ss", f"{start}", "-t", f"{seconds:.3f}", "-i", src, "-f", "lavfi", "-t", f"{seconds:.3f}", "-i", "anullsrc=r=48000:cl=stereo",
             "-vf", vf, "-map", "0:v", "-map", "1:a", "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-fps_mode", "cfr", "-video_track_timescale", "15360", "-c:a", "aac", out])


def end_card(seconds, out):
    """The logo over the burning panel, blurred and dark; the demo and the date coming in after it."""
    src = os.path.join(DL, "04_fogo.mp4")
    pngs = [(0.0, [([("DEAD", False), ("AIR", False)], 230, 0.28)]),
            (0.8, [([("DEMO", True), ("NO", True), ("LINK", True), ("DO", True), ("PERFIL", True)], 92, 0.44)]),
            (1.6, [([("STEAM", False), ("18/11", False)], 70, 0.52), ([("COMPLETO", False), ("DE", True), ("GRAÇA", True)], 70, 0.565)])]
    frames = int(seconds * FPS)
    inputs = ["-ss", "5", "-t", f"{seconds:.3f}", "-i", src]
    chain = [f"[0:v]{frame(0.5)}zoompan=z='1.1+0.06*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s={W}x{H}:fps={FPS},"
             f"boxblur=12:2,eq=brightness=-0.22:saturation=0.8[b0]"]
    for k, (at, rows) in enumerate(pngs):
        png = os.path.join(TMP, f"end_{k}.png")
        text_png(rows, png)
        inputs += ["-i", png]
        chain.append(f"[b{k}][{k + 1}:v]overlay=0:0:enable='gte(t,{at})'[b{k + 1}]")
    chain.append(f"[b{len(pngs)}]format=yuv420p[v]")
    run(inputs + ["-filter_complex", ";".join(chain), "-map", "[v]", "-map", "0:a", "-af", "aresample=48000,aformat=channel_layouts=stereo,volume=0.25",
                  "-r", str(FPS), "-t", f"{seconds:.3f}", "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-fps_mode", "cfr", "-video_track_timescale", "15360", "-c:a", "aac", out])


def main():
    os.makedirs(TMP, exist_ok=True)
    pieces, voice_at, hits, screams, extra, t = [], [], [], [], [], 0.0
    for i, line in enumerate(LINES):
        secs = line_seconds(i, line)
        line_clips = []
        if line.get("end"):
            p = os.path.join(TMP, f"l{i:02d}_end.mp4")
            end_card(secs, p)
            line_clips.append(p)
        else:
            for k, (src, start, share, fx_x, fx) in enumerate(line["shots"]):
                p = os.path.join(TMP, f"l{i:02d}_{k}.mp4")
                shot(src, start, secs * share, fx_x, fx, p)
                line_clips.append(p)
        # the line's captions over its own shots
        joined = os.path.join(TMP, f"l{i:02d}.mp4")
        lst = os.path.join(TMP, f"l{i:02d}.txt")
        open(lst, "w").write("".join(f"file '{c}'\n" for c in line_clips))
        run(["-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", joined + ".raw.mp4"])
        text = line["say"]
        if text and not line.get("end"):
            caption(joined + ".raw.mp4", text, secs, joined, f"l{i:02d}")
        else:
            os.replace(joined + ".raw.mp4", joined)
        pieces.append(joined)
        voice_at.append(t)
        if line.get("hit"):
            hits.append(t + secs - 0.25)
        for off, sfx, vol in line.get("sfx", []):   # (a line's own sounds, at their moments)
            extra.append((t + off, sfx, vol))
        if line.get("scare"):   # (the boom, and the scream on top of it)
            hits.append(t + line.get("hit_at", 0.6))
            screams.append(t + line.get("hit_at", 0.6))
        t += secs
    # the cut, then the sound: game bed (already in), Allan's voice at each line's start, a boom on each hit
    lst = os.path.join(TMP, "all.txt")
    open(lst, "w").write("".join(f"file '{p}'\n" for p in pieces))
    body = os.path.join(TMP, "body.mp4")
    # (re-encoded: the pieces' timebases differ, and a stream copy would stretch the video to minutes)
    run(["-f", "concat", "-safe", "0", "-i", lst, "-vf", f"fps={FPS},setpts=N/({FPS}*TB)", "-af", "aresample=async=1",
         "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-fps_mode", "cfr", "-video_track_timescale", "15360", "-c:a", "aac", "-b:a", "192k", body])
    total = dur(body)
    inputs, mix, n = ["-i", body], ["[0:a]volume=1.0[g]"], 1
    labels = ["[g]"]
    for i, at in enumerate(voice_at):
        take = take_path(i)
        if LINES[i]["say"] and os.path.exists(take):
            inputs += ["-i", take]
            mix.append(f"[{n}:a]adelay={int(at * 1000)}|{int(at * 1000)},volume=1.6[v{n}]")
            labels.append(f"[v{n}]"); n += 1
    for at in screams:
        extra += [(at, SCREAM, 1.5), (at, SCARE_HIT, 1.3)]
    for at, sfx, vol in extra:
        if True:
            inputs += ["-i", sfx]
            mix.append(f"[{n}:a]aresample=48000,aformat=channel_layouts=stereo,adelay={int(at * 1000)}|{int(at * 1000)},volume={vol}[s{n}]")
            labels.append(f"[s{n}]"); n += 1
    boom = "+".join(f"0.95*sin(2*PI*44*(t-{h:.2f}))*exp(-4*(t-{h:.2f}))*gte(t\\,{h:.2f})" for h in hits) or "0"
    inputs += ["-f", "lavfi", "-t", f"{total:.2f}", "-i", f"aevalsrc={boom}:s=48000"]
    mix.append(f"[{n}:a]lowpass=f=140,volume=1.2,aformat=channel_layouts=stereo[b]")
    labels.append("[b]")
    filt = ";".join(mix) + ";" + "".join(labels) + f"amix=inputs={len(labels)}:normalize=0,alimiter=limit=0.95[a]"
    run(inputs + ["-filter_complex", filt, "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k",
                  "-movflags", "+faststart", OUT])
    print(OUT, f"{total:.1f}s", "voz:" , "sim" if n > 1 else "ainda não (legendas no tempo estimado)")


if __name__ == "__main__":
    main()

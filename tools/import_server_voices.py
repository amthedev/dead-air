#!/usr/bin/env python3
"""The dubbing site's takes into the game (Allan, 19/10: "o jogo não tá usando as vozes do servidor").

Downloads each take of the chosen voice actors from the dubbing server's admin API, cleans and levels
it, and writes it where the game looks for voiced lines (assets/audio/voice/pt_BR/<line_id>.ogg).

    ADMIN_KEY=... python3 tools/import_server_voices.py            # then: $GODOT --headless --path . --editor --quit

Who speaks (CAST): the operator / ENSAIO in Lucas Gabriel's takes (replacing the synthesized ones),
Hellem in her actress's (only the lines the game does not have yet: hers were imported on 19/10),
Teo in Gustavo's (20/10; the lines he has not recorded keep the synthesized Teo). --only <char>
imports one of them. The mouse/key clicks around a take are cut off (voice_denoise.voice_span).
--force re-imports every line of the cast, --dry-run lists what would change.

Each take: the room's hiss taken out by its own measured profile (tools/voice_denoise.py, gentle; a
take with no voice in it, a stage direction recorded as room noise, gets no file), high-pass at 75 Hz
(desk and air), a light second denoise, a little presence (3 kHz), de-essed, a
gentle compressor, the silence trimmed at both ends (a breath of 60 ms kept), short fades, levelled
to -19 LUFS as the game's other voices, mono Ogg Vorbis (oggenc: brew install vorbis-tools). The key stays in the environment, never here.
"""
import argparse, json, os, subprocess, sys, tempfile, urllib.request

SERVER = os.environ.get("DEAD_AIR_SERVER", "https://deadair.squareweb.app")
UA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126 Safari/537.36"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEST = os.path.join(ROOT, "assets", "audio", "voice", "pt_BR")
# Which server take each bundled line is (its "updated" stamp): VoiceSync does not download a take the
# game already carries cleaned up (the raw one would win over it, quiet and untreated).
BUNDLE = os.path.join(ROOT, "data", "voice_bundle.json")
FF = "/opt/homebrew/bin/ffmpeg" if os.path.exists("/opt/homebrew/bin/ffmpeg") else "ffmpeg"
OGGENC = "/opt/homebrew/bin/oggenc" if os.path.exists("/opt/homebrew/bin/oggenc") else "oggenc"   # (brew install vorbis-tools)

# character on the site -> (the actor's user id there, replace the game's existing lines?)
CAST = {
    "operador": (7, True),    # Lucas Gabriel: the operator and the ENSAIO (were synthesized)
    "hellem": (3, False),     # her actress: only lines still missing in the game
    "teo": (11, True),        # Gustavo (20/10): his takes replace the synthesized Teo, line by line
}

# Lines the game carries as a montage of a take and something else (m04.mara.confess: its first
# sentence synthesized, then her take): not overwritten by a plain take.
KEEP = {"m04.mara.confess"}

CHAIN = ",".join([
    "highpass=f=75",
    "afftdn=nr=6:nf=-60:tn=1",   # (a light pass after voice_denoise.py)
    "equalizer=f=3000:width_type=o:w=1.5:g=2",
    "deesser=i=0.3",
    "acompressor=threshold=-20dB:ratio=2.5:attack=8:release=120:makeup=2",
    "silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.06",
    "areverse,silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.06,areverse",
    "afade=t=in:d=0.02",
    "areverse,afade=t=in:d=0.15:curve=qsin,areverse",   # (some takes stop on the word: a soft end, not a click)
])
LOUD = "loudnorm=I=-19:TP=-2:LRA=9"   # two passes: measured first (one pass misses on short takes)


def level(src: str, dst: str) -> None:
    import re
    m = subprocess.run([FF, "-hide_banner", "-i", src, "-af", LOUD + ":print_format=json", "-f", "null", "-"],
                       capture_output=True, text=True).stderr
    j = json.loads(re.findall(r"\{[^{}]*\}", m)[-1])
    second = (f"{LOUD}:measured_I={j['input_i']}:measured_TP={j['input_tp']}:measured_LRA={j['input_lra']}"
              f":measured_thresh={j['input_thresh']}:offset={j['target_offset']}:linear=true,aresample=48000")
    r = subprocess.run([FF, "-hide_banner", "-loglevel", "error", "-y", "-i", src, "-af", second, "-c:a", "pcm_s16le", dst],
                       capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(f"{dst}: {r.stderr[-300:]}")


def api(path, key, raw=False):
    req = urllib.request.Request(SERVER + path, headers={"X-Admin": key, "User-Agent": UA})
    data = urllib.request.urlopen(req, timeout=90).read()
    return data if raw else json.loads(data)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--only", default="", help="one character of the cast (operador, hellem, teo)")
    a = ap.parse_args()
    key = os.environ.get("ADMIN_KEY", "")
    if not key:
        sys.exit("ADMIN_KEY no ambiente (a chave do painel /aladim)")
    done, kept, missing = [], [], []
    bundle = json.load(open(BUNDLE)) if os.path.exists(BUNDLE) else {}
    no_voice = []
    with tempfile.TemporaryDirectory() as tmp:
        todo = []   # (line_id, raw path, out path)
        for char, (uid, replace) in CAST.items():
            if a.only and char != a.only:
                continue
            for line in api(f"/api/admin/lines/{char}", key)["lines"]:
                lid = line["id"]
                out = os.path.join(DEST, lid + ".ogg")
                take = next((t for t in line["takes"] if t["user_id"] == uid), None)
                if take is None:
                    missing.append(lid)
                    continue
                if lid in KEEP or (os.path.exists(out) and not (replace or a.force)):
                    if not a.dry_run:
                        bundle[lid] = take["updated"]
                    kept.append(lid)
                    continue
                if a.dry_run:
                    done.append(lid)
                    continue
                raw = os.path.join(tmp, lid + ".wav")
                with open(raw, "wb") as f:
                    f.write(api(f"/api/admin/take/{uid}/{char}/{lid}", key, raw=True))
                bundle[lid] = take["updated"]
                todo.append((lid, raw, out))
        if todo:
            # the room's hiss out of each take, measured on it (voice_denoise.py, through uv)
            pairs = []
            for lid, raw, _ in todo:
                pairs += [raw, raw[:-4] + ".nr.wav"]
            r = subprocess.run(["uv", "run", "-q", "--with", "noisereduce", "--with", "soundfile", "--with", "numpy",
                                "python3", os.path.join(ROOT, "tools", "voice_denoise.py")] + pairs, capture_output=True, text=True)
            if r.returncode != 0:
                sys.exit("voice_denoise: " + r.stderr[-400:])
            for lid, raw, out in todo:
                nr = raw[:-4] + ".nr.wav"
                if not os.path.exists(nr):   # no voice in it (a stage direction recorded as room noise)
                    no_voice.append(lid)
                    bundle.pop(lid, None)
                    if os.path.exists(out):
                        os.remove(out)
                    continue
                clean = raw[:-4] + ".clean.wav"
                r = subprocess.run([FF, "-hide_banner", "-loglevel", "error", "-y", "-i", nr, "-ac", "1", "-af", CHAIN,
                                    "-c:a", "pcm_s16le", clean], capture_output=True, text=True)
                if r.returncode != 0:
                    sys.exit(f"{lid}: {r.stderr[-300:]}")
                levelled = raw[:-4] + ".level.wav"
                level(clean, levelled)
                # (Ogg Vorbis by Xiph's encoder: this ffmpeg has no libvorbis)
                r = subprocess.run([OGGENC, "-Q", "-q", "6", "-o", out, levelled], capture_output=True, text=True)
                if r.returncode != 0:
                    sys.exit(f"{lid}: {r.stderr[-300:]}")
                done.append(lid)
    if not a.dry_run:
        with open(BUNDLE, "w") as f:
            json.dump(dict(sorted(bundle.items())), f, indent=1)
            f.write("\n")
    print(json.dumps({"importadas": len(done), "mantidas": len(kept), "sem_voz": no_voice, "sem_gravação": missing,
                      "linhas": done}, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()

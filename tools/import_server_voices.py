#!/usr/bin/env python3
"""The dubbing site's takes into the game (Allan, 19/10: "o jogo não tá usando as vozes do servidor").

Downloads each take of the chosen voice actors from the dubbing server's admin API, cleans and levels
it, and writes it where the game looks for voiced lines (assets/audio/voice/pt_BR/<line_id>.ogg).

    ADMIN_KEY=... python3 tools/import_server_voices.py            # then: $GODOT --headless --path . --editor --quit

Who speaks (CAST): the operator / ENSAIO in Lucas Gabriel's takes (replacing the synthesized ones),
Hellem in her actress's (only the lines the game does not have yet: hers were imported on 19/10).
--force re-imports every line of the cast, --dry-run lists what would change.

Each take: high-pass at 75 Hz (desk and air), a light denoise, a little presence (3 kHz), de-essed, a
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
}

CHAIN = ",".join([
    "highpass=f=75",
    "afftdn=nr=10:nf=-55:tn=1",
    "equalizer=f=3000:width_type=o:w=1.5:g=2",
    "deesser=i=0.3",
    "acompressor=threshold=-20dB:ratio=2.5:attack=8:release=120:makeup=2",
    "silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.06",
    "areverse,silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.06,areverse",
    "afade=t=in:d=0.02",
    "areverse,afade=t=in:d=0.05,areverse",
    "loudnorm=I=-19:TP=-2:LRA=9",
    "aresample=48000",
])


def api(path, key, raw=False):
    req = urllib.request.Request(SERVER + path, headers={"X-Admin": key, "User-Agent": UA})
    data = urllib.request.urlopen(req, timeout=90).read()
    return data if raw else json.loads(data)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()
    key = os.environ.get("ADMIN_KEY", "")
    if not key:
        sys.exit("ADMIN_KEY no ambiente (a chave do painel /aladim)")
    done, kept, missing = [], [], []
    bundle = json.load(open(BUNDLE)) if os.path.exists(BUNDLE) else {}
    with tempfile.TemporaryDirectory() as tmp:
        for char, (uid, replace) in CAST.items():
            for line in api(f"/api/admin/lines/{char}", key)["lines"]:
                lid = line["id"]
                out = os.path.join(DEST, lid + ".ogg")
                take = next((t for t in line["takes"] if t["user_id"] == uid), None)
                if take is None:
                    missing.append(lid)
                    continue
                if not a.dry_run:
                    bundle[lid] = take["updated"]
                if os.path.exists(out) and not (replace or a.force):
                    kept.append(lid)
                    continue
                if a.dry_run:
                    done.append(lid)
                    continue
                raw = os.path.join(tmp, lid + ".wav")
                with open(raw, "wb") as f:
                    f.write(api(f"/api/admin/take/{uid}/{char}/{lid}", key, raw=True))
                clean = os.path.join(tmp, lid + ".clean.wav")
                r = subprocess.run([FF, "-hide_banner", "-loglevel", "error", "-y", "-i", raw, "-ac", "1", "-af", CHAIN,
                                    "-c:a", "pcm_s16le", clean], capture_output=True, text=True)
                if r.returncode != 0:
                    sys.exit(f"{lid}: {r.stderr[-300:]}")
                # (Ogg Vorbis by Xiph's encoder: this ffmpeg has no libvorbis)
                r = subprocess.run([OGGENC, "-Q", "-q", "6", "-o", out, clean], capture_output=True, text=True)
                if r.returncode != 0:
                    sys.exit(f"{lid}: {r.stderr[-300:]}")
                done.append(lid)
    if not a.dry_run:
        with open(BUNDLE, "w") as f:
            json.dump(dict(sorted(bundle.items())), f, indent=1)
            f.write("\n")
    print(json.dumps({"importadas": len(done), "mantidas": len(kept), "sem_gravação": missing,
                      "linhas": done}, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()

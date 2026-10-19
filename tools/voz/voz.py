#!/usr/bin/env python3
"""Gravador de voz do DEAD AIR (Allan, 18/10): grava a narração frase por frase, trata a voz para o
microfone do Mac e monta tudo sobre o vídeo, cada frase no seu ponto do roteiro.

    python3 tools/voz/voz.py            (abre http://localhost:8765 no navegador)

- Calibrar: 3 s de silêncio da sala; o ruído medido define quanto o filtro de chiado tira.
- Cada frase: gravar (espaço), parar (espaço), ouvir, regravar. A gravação nova substitui a antiga.
- Tratamento (ffmpeg): corte de graves abaixo de 80 Hz, redução de chiado pelo ruído medido, menos
  "caixa" (200 Hz), mais presença (3,5 kHz), de-esser, compressor, silêncio cortado no começo e no
  fim, volume uniforme (-16 LUFS).
- Montar: cada frase começa no seu tempo do roteiro, ou logo depois da anterior (0,25 s) se a
  anterior passar; o som do jogo abaixa enquanto a voz fala. Saída: o vídeo com a voz e a voz sozinha.
Só usa a biblioteca padrão do Python e o ffmpeg; nada sai do computador.
"""
import http.server, json, os, re, subprocess, threading, webbrowser

PORT = 8765
FF = "/opt/homebrew/bin/ffmpeg"
HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.environ.get("VOZ_DATA") or os.path.expanduser("~/Downloads/DEAD_AIR_voz")   # (VOZ_DATA: a test folder)
VIDEO = os.path.expanduser("~/Downloads/DEAD_AIR_gameplay/DEAD_AIR_fala_vertical.mp4")
OUT_DIR = os.environ.get("VOZ_DATA") or os.path.expanduser("~/Downloads")
OUT_VIDEO = os.path.join(OUT_DIR, "DEAD_AIR_fala_com_voz.mp4")
OUT_VOICE = os.path.join(OUT_DIR, "DEAD_AIR_voz_narracao.wav")
STATE = os.path.join(DATA, "estado.json")
GAP = 0.4      # the breath between one line and the next (Allan, 19/10: no long silences)
GAME_VOLUME = 0.5   # the game's own sound at half (Allan, 19/10)

DEFAULT_LINES = [
    {"cue": 0.0, "text": "Faz dois anos que eu tô criando esse jogo de terror sozinho. E esse homem que aparece nele… é o meu pai."},
    {"cue": 5.0, "text": "Meu nome é Allan. O jogo se chama Dead Air: você é o operador de uma estação de rádio no subsolo, e precisa guiar uma mulher pela cidade antes que algo chamado Eco apague tudo."},
    {"cue": 20.0, "text": "Meu pai morreu enquanto eu fazia esse jogo. Coloquei ele aqui dentro… como uma forma de ele continuar comigo."},
    {"cue": 30.0, "text": "Hoje eu preciso trabalhar pra me manter, e quase não sobra tempo pro jogo. Cada hora nele eu tiro de onde não tenho."},
    {"cue": 48.0, "text": "Por isso eu lancei uma demo. O link tá no meu perfil. Quem comprar a demo agora vai receber a versão completa na Steam de graça, quando ela sair."},
    {"cue": 62.0, "text": "Se você gosta de terror e quer ver esse jogo terminado… me ajuda. Link no perfil. Dead Air."},
]

lock = threading.Lock()


def load():
    if os.path.exists(STATE):
        with open(STATE) as f:
            return json.load(f)
    return {"noise_db": None, "lines": [dict(l, take=None, dur=None) for l in DEFAULT_LINES]}


def save(st):
    with open(STATE, "w") as f:
        json.dump(st, f, ensure_ascii=False, indent=1)


def ff(args):
    return subprocess.run([FF, "-hide_banner", "-y"] + args, capture_output=True, text=True)


def duration(path):
    r = subprocess.run(["/opt/homebrew/bin/ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                       capture_output=True, text=True)
    try:
        return float(r.stdout.strip())
    except ValueError:
        return 0.0


def measure_noise(raw):
    """The room's noise floor in dB (RMS of the silence take)."""
    r = ff(["-i", raw, "-af", "astats=metadata=0:reset=0", "-f", "null", "-"])
    m = re.findall(r"RMS level dB:\s*(-?[\d.]+|-inf)", r.stderr)
    vals = [float(v) for v in m if v != "-inf"]
    return round(min(vals), 1) if vals else -60.0


def chain(noise_db, smart=False):
    # The noise filter's floor sits a little above what the room measured (its range: -80..-20 dB).
    noise = noise_db if noise_db is not None else -55.0
    nf = max(-80.0, min(-20.0, noise + 3.0))
    # A noisy room (a fan, the street: -40 dB and up) gets a stronger reduction, and the silence is
    # cut a little above its own floor (at a fixed -45 dB the room's hiss read as voice: nothing cut).
    nr = 14 if noise < -50.0 else (20 if noise < -42.0 else 26)
    if smart:   # (the room's fingerprint already taken out: only a light polish here)
        nr = 6
    cut = max(-45.0, noise + 7.0)
    return ",".join([
        "highpass=f=80",
        f"afftdn=nr={nr}:nf={nf}:tn=1",
        "agate=threshold=%.4f:ratio=3:attack=5:release=180" % (10 ** ((noise + 6.0) / 20.0)),
        "equalizer=f=200:width_type=o:w=1.2:g=-2.5",
        "equalizer=f=3500:width_type=o:w=1.5:g=3",
        "deesser=i=0.35",
        "acompressor=threshold=-22dB:ratio=3:attack=6:release=90:makeup=3",
        # trim the silence at the start, and (reversed) at the end
        f"silenceremove=start_periods=1:start_threshold={cut}dB:start_silence=0.06",
        f"areverse,silenceremove=start_periods=1:start_threshold={cut}dB:start_silence=0.12,areverse",
        "afade=t=in:d=0.03",
        "loudnorm=I=-16:TP=-1.5:LRA=9",
        "aresample=48000",
    ])


def denoise(raw):
    """The smart pass (denoise.py): the room's fingerprint from the calibration taken out of the take.
    Returns a clean wav, or the raw take when there is no calibration or the pass fails."""
    noise_raw = os.path.join(DATA, "silencio.raw")
    if not os.path.exists(noise_raw):
        return raw
    take_wav = os.path.join(DATA, "_take.wav")
    noise_wav = os.path.join(DATA, "_noise.wav")
    clean_wav = os.path.join(DATA, "_clean.wav")
    ff(["-i", raw, "-ac", "1", "-ar", "48000", "-c:a", "pcm_s16le", take_wav])
    ff(["-i", noise_raw, "-ac", "1", "-ar", "48000", "-c:a", "pcm_s16le", noise_wav])
    r = subprocess.run(["uv", "run", "--quiet", "--with", "noisereduce", "--with", "soundfile", "python3",
                        os.path.join(HERE, "denoise.py"), take_wav, noise_wav, clean_wav], capture_output=True, text=True)
    return clean_wav if r.returncode == 0 and os.path.exists(clean_wav) else raw


def process(i, raw, st):
    out = os.path.join(DATA, f"frase_{i + 1:02d}.wav")
    src = denoise(raw)
    smart = src != raw
    r = ff(["-i", src, "-ac", "1", "-af", chain(st.get("noise_db"), smart), "-c:a", "pcm_s16le", out])
    if r.returncode != 0:
        raise RuntimeError(r.stderr[-400:])
    return out


def plan(st):
    """When each line starts in the video: one after the other, a breath (GAP) apart, from the
    first line's cue (Allan, 19/10: the cues left too long without his voice)."""
    t_free, out = float(st["lines"][0]["cue"]) if st["lines"] else 0.0, []
    for l in st["lines"]:
        start = t_free
        out.append(round(start, 2))
        if l.get("dur"):
            t_free = start + float(l["dur"]) + GAP
    return out


def build(st):
    takes = [(i, l) for i, l in enumerate(st["lines"]) if l.get("take")]
    if not takes:
        raise RuntimeError("Nenhuma frase gravada ainda.")
    starts = plan(st)
    vlen = duration(VIDEO)
    args = ["-i", VIDEO]
    parts = []
    for n, (i, l) in enumerate(takes, start=1):
        args += ["-i", os.path.join(DATA, f"frase_{i + 1:02d}.wav")]
        ms = int(starts[i] * 1000)
        parts.append(f"[{n}:a]aformat=sample_rates=48000:channel_layouts=stereo,adelay={ms}|{ms}[v{n}]")
    vin = "".join(f"[v{n}]" for n in range(1, len(takes) + 1))
    filt = ";".join(parts) + f";{vin}amix=inputs={len(takes)}:normalize=0,apad=whole_dur={vlen}[voice];" \
        "[voice]asplit=3[vk][vm][vo];" \
        f"[0:a]aformat=sample_rates=48000:channel_layouts=stereo,volume={GAME_VOLUME}[game];" \
        "[game][vk]sidechaincompress=threshold=0.02:ratio=8:attack=30:release=400[duck];" \
        "[duck][vm]amix=inputs=2:normalize=0,loudnorm=I=-14:TP=-1.5:LRA=11,aresample=48000[mix]"
    r = ff(args + ["-filter_complex", filt, "-map", "0:v", "-map", "[mix]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k",
                   "-shortest", "-movflags", "+faststart", OUT_VIDEO,
                   "-map", "[vo]", "-t", str(vlen), "-c:a", "pcm_s16le", OUT_VOICE])
    if r.returncode != 0:
        raise RuntimeError(r.stderr[-600:])
    over = []
    return {"video": OUT_VIDEO, "voz": OUT_VOICE, "starts": starts, "passaram": over, "fim": round(max(
        starts[i] + (l.get("dur") or 0) for i, l in enumerate(st["lines"])), 1), "video_len": round(vlen, 1)}


class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def _send(self, code, body, ctype="application/json"):
        data = body if isinstance(body, bytes) else json.dumps(body, ensure_ascii=False).encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/":
            with open(os.path.join(HERE, "voz.html"), "rb") as f:
                return self._send(200, f.read(), "text/html; charset=utf-8")
        if self.path == "/api/state":
            with lock:
                st = load()
            return self._send(200, dict(st, starts=plan(st), video=os.path.exists(VIDEO)))
        m = re.fullmatch(r"/audio/frase_(\d\d)\.wav(\?.*)?", self.path)
        if m:
            p = os.path.join(DATA, f"frase_{m.group(1)}.wav")
            if os.path.exists(p):
                with open(p, "rb") as f:
                    return self._send(200, f.read(), "audio/wav")
        self._send(404, {"erro": "não achei"})

    def do_POST(self):
        n = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(n)
        try:
            with lock:
                st = load()
                if self.path == "/api/calibrate":
                    raw = os.path.join(DATA, "silencio.raw")
                    with open(raw, "wb") as f:
                        f.write(body)
                    st["noise_db"] = measure_noise(raw)
                    save(st)
                    return self._send(200, {"noise_db": st["noise_db"]})
                m = re.fullmatch(r"/api/take/(\d+)", self.path)
                if m:
                    i = int(m.group(1))
                    raw = os.path.join(DATA, f"frase_{i + 1:02d}.raw")
                    with open(raw, "wb") as f:
                        f.write(body)
                    out = process(i, raw, st)
                    st["lines"][i]["take"] = os.path.basename(out)
                    st["lines"][i]["dur"] = round(duration(out), 2)
                    save(st)
                    return self._send(200, dict(st, starts=plan(st)))
                if self.path == "/api/lines":
                    new = json.loads(body)
                    for i, l in enumerate(new):
                        if i < len(st["lines"]):
                            st["lines"][i]["text"] = l["text"]
                            st["lines"][i]["cue"] = float(l["cue"])
                        else:
                            st["lines"].append({"text": l["text"], "cue": float(l["cue"]), "take": None, "dur": None})
                    save(st)
                    return self._send(200, dict(st, starts=plan(st)))
                if self.path == "/api/build":
                    return self._send(200, build(st))
                if self.path == "/api/open":
                    subprocess.run(["open", "-R", OUT_VIDEO])
                    return self._send(200, {})
        except Exception as e:   # (shown in the page)
            return self._send(500, {"erro": str(e)})
        self._send(404, {"erro": "não achei"})


if __name__ == "__main__":
    os.makedirs(DATA, exist_ok=True)
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", PORT), H)
    print(f"Gravador aberto em http://localhost:{PORT}  (Ctrl+C para fechar)")
    if not os.environ.get("VOZ_DATA"):
        threading.Timer(0.6, lambda: webbrowser.open(f"http://localhost:{PORT}")).start()
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass

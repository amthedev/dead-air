#!/usr/bin/env python3
"""Reads the testers' night records (user://playtests/*.json, written by PlaytestLog) and says, in
plain Portuguese, how each night went: how long it took, how it ended, what the game refused and
why, where the player went quiet for a long time (and what came just before), pauses and leaving the
window, and how the machine ran it.

  python3 tools/playtest_report.py <folder or .zip or files...>

Where the files are on the tester's machine:
  Windows: %APPDATA%\\Godot\\app_userdata\\DEAD AIR\\playtests
  Linux / Steam Deck: ~/.local/share/godot/app_userdata/DEAD AIR/playtests
  macOS: ~/Library/Application Support/Godot/app_userdata/DEAD AIR/playtests
"""
import json
import sys
import zipfile
from collections import Counter
from pathlib import Path

QUIET = 90.0   # real seconds without an action that count as "stuck or reading"


def records(args):
    for a in args:
        p = Path(a).expanduser()
        if p.is_dir():
            for f in sorted(p.glob("*.json")):
                yield f.name, json.loads(f.read_text(encoding="utf-8"))
        elif p.suffix == ".zip":
            with zipfile.ZipFile(p) as z:
                for n in sorted(z.namelist()):
                    if n.endswith(".json"):
                        yield n, json.loads(z.read(n).decode("utf-8"))
        elif p.is_file():
            yield p.name, json.loads(p.read_text(encoding="utf-8"))


def clock(t):
    t = int(t)
    return f"{t // 3600:02d}:{t % 3600 // 60:02d}:{t % 60:02d}"


def mins(s):
    return f"{s / 60:.1f} min"


def describe(intent):
    kind = intent.get("type", "?")
    rest = ", ".join(f"{k}={v}" for k, v in intent.items() if k != "type")
    return f"{kind}({rest})" if rest else kind


def frame_percentile(counts, q):
    rows = sorted((int(ms), n) for ms, n in counts.items())
    total = sum(n for _, n in rows)
    if not total:
        return 0
    seen = 0
    for ms, n in rows:
        seen += n
        if seen >= total * q:
            return ms
    return rows[-1][0]


def report(name, r):
    m = r.get("machine", {})
    perf = r.get("perf", {})
    intents = r.get("intents", [])
    events = r.get("events", [])
    print(f"\n=== {name}")
    print(f"Noite {r.get('mission')} · começou {r.get('started')}" + (" (de um save)" if r.get("from_save") else ""))
    end = r.get("outcome") or next((e["e"] for e in reversed(events) if e["e"] in ("menu", "quit", "left")), "sem fim registrado")
    print(f"Duração: {mins(r.get('real_seconds', 0))} reais · relógio {clock(r.get('clock_start', 0))} → {clock(r.get('clock_end', 0))} · fim: {end}")
    failed = [x for x in intents if not x.get("ok")]
    print(f"Ações: {len(intents)} ({len(failed)} recusadas)")
    for (kind, why), n in Counter((x["i"].get("type"), x.get("why", "?")) for x in failed).most_common(6):
        print(f"  recusada {n}×: {kind} — motivo {why}")
    last_r, last_t = 0.0, r.get("clock_start", 0)
    last = "início da noite"
    quiet = []
    for x in intents:
        gap = x["r"] - last_r
        if gap >= QUIET:
            quiet.append((gap, last_r, last_t, x["t"], last, describe(x["i"])))
        last_r, last_t, last = x["r"], x["t"], describe(x["i"])
    tail = r.get("real_seconds", 0) - last_r
    if tail >= QUIET:
        quiet.append((tail, last_r, last_t, r.get("clock_end", 0), last, "fim do registro"))
    if quiet:
        print(f"Silêncios de mais de {int(QUIET)} s (travado, lendo ou esperando):")
        for gap, at, t0, t1, before, after in sorted(quiet, reverse=True)[:6]:
            print(f"  {gap:.0f} s a partir de {mins(at)} (relógio {clock(t0)} → {clock(t1)}): depois de {before} → {after}")
    kinds = Counter(e["e"] for e in events)
    paused = 0.0
    since = None
    for e in events:
        if e["e"] == "pause":
            since = e["r"]
        elif e["e"] == "resume" and since is not None:
            paused += e["r"] - since
            since = None
    print(f"Pausas: {kinds.get('pause', 0)} ({mins(paused)}) · saiu da janela: {kinds.get('focus_out', 0)}×")
    story = [e["v"] for e in events if e["e"] == "event"]
    if story:
        print("Acontecimentos: " + ", ".join(story[:14]) + (" …" if len(story) > 14 else ""))
    counts = perf.get("frame_ms_counts", {})
    if perf.get("frames"):
        avg = perf.get("avg_ms", 0)
        p99 = frame_percentile(counts, 0.99)
        slow = perf.get("slow_frames", 0) / max(perf["frames"], 1)
        print(f"Desempenho: média {1000 / max(avg, 0.01):.0f} fps ({avg} ms) · 1% piores ≥ {p99} ms · "
              f"{slow:.1%} dos quadros abaixo de 30 fps · pior {perf.get('worst_ms')} ms · memória de vídeo máx {perf.get('video_mem_max_mb')} MB")
    print(f"Máquina: {m.get('gpu')} ({m.get('driver')}) · {m.get('cpu')} · {m.get('os')} {m.get('os_version')} · "
          f"tela {m.get('screen')} janela {m.get('window')} · preset {m.get('quality')} escala {m.get('render_scale')} "
          f"vsync {m.get('vsync')} tela cheia {m.get('fullscreen')}" + (" · Steam Deck" if m.get("steam_deck") else ""))


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    found = False
    for name, r in records(sys.argv[1:]):
        found = True
        report(name, r)
    if not found:
        print("nenhum registro encontrado")
    return 0


if __name__ == "__main__":
    sys.exit(main())

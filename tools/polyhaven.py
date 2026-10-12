#!/usr/bin/env python3
"""Downloads CC0 assets from Poly Haven (https://polyhaven.com, all CC0) into the project.

  python3 tools/polyhaven.py model <id> [--res 2k]      -> assets/models/cc0/<id>/<id>.gltf (+ bin, textures)
  python3 tools/polyhaven.py texture <id> [--res 2k]    -> assets/textures/cc0/<id>/{color,normal,roughness,ao,disp}.jpg
  python3 tools/polyhaven.py search <words...>          -> matching asset ids (models and textures)

Every download is appended to docs/CREDITS.md (CC0 needs no attribution; we keep the record for the
Steam AI/asset disclosure and the credits screen). Stdlib only.
"""

import argparse
import json
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
API = "https://api.polyhaven.com"
CREDITS = ROOT / "docs" / "CREDITS.md"
UA = {"User-Agent": "DEAD-AIR-dev/1.0 (CC0 asset fetch)"}


def get_json(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return json.load(r)


def download(url, dest):
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 0:
        return
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180) as r, dest.open("wb") as f:
        while chunk := r.read(1 << 20):
            f.write(chunk)


def credit(kind, asset_id, use):
    line = f"| {asset_id} | Poly Haven ({kind}) | {use} |\n"
    text = CREDITS.read_text() if CREDITS.exists() else ""
    header = "## Poly Haven (CC0)\n\nFonte: [polyhaven.com](https://polyhaven.com), licença CC0 1.0.\n\n| Asset | Tipo | Uso |\n|---|---|---|\n"
    if "## Poly Haven (CC0)" not in text:
        text = text.rstrip() + "\n\n" + header
    if f"| {asset_id} |" not in text:
        text = text.rstrip() + "\n" + line
    CREDITS.write_text(text)


def cmd_model(args):
    files = get_json(f"{API}/files/{args.id}")
    entry = files["gltf"][args.res]["gltf"]
    dest = ROOT / "assets" / "models" / "cc0" / args.id
    download(entry["url"], dest / f"{args.id}.gltf")
    for rel, inc in entry.get("include", {}).items():
        download(inc["url"], dest / rel)
    credit("modelo", args.id, args.use)
    print(dest.relative_to(ROOT))


def cmd_texture(args):
    files = get_json(f"{API}/files/{args.id}")
    dest = ROOT / "assets" / "textures" / "cc0" / args.id
    maps = {"Diffuse": "color", "nor_gl": "normal", "Rough": "roughness", "AO": "ao", "Displacement": "disp", "Metal": "metal"}
    for key, name in maps.items():
        if key in files and args.res in files[key]:
            fmt = "jpg" if "jpg" in files[key][args.res] else next(iter(files[key][args.res]))
            download(files[key][args.res][fmt]["url"], dest / f"{name}.{fmt}")
    credit("textura", args.id, args.use)
    print(dest.relative_to(ROOT))


def cmd_search(args):
    words = [w.lower() for w in args.words]
    for kind in ("models", "textures"):
        assets = get_json(f"{API}/assets?t={kind}")
        for aid, a in assets.items():
            hay = " ".join([aid, a.get("name", "")] + a.get("tags", []) + a.get("categories", [])).lower()
            if all(w in hay for w in words):
                print(f"{kind[:-1]:<8} {aid}")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    for name, fn in (("model", cmd_model), ("texture", cmd_texture)):
        s = sub.add_parser(name)
        s.add_argument("id")
        s.add_argument("--res", default="2k")
        s.add_argument("--use", default="")
        s.set_defaults(fn=fn)
    s = sub.add_parser("search")
    s.add_argument("words", nargs="+")
    s.set_defaults(fn=cmd_search)
    args = p.parse_args()
    args.fn(args)


if __name__ == "__main__":
    main()

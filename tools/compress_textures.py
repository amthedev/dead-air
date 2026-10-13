#!/usr/bin/env python3
"""Every texture a 3D model or surface uses goes to the GPU compressed and with mipmaps.

Godot imports a new image losslessly and only switches it to "VRAM Compressed" when the editor sees
it used in 3D ("detect_3d"); this project imports headless, so that never happened. On 13/10/2026
the station held 6.9 GB of video memory in chapter 1 (an RTX 2050 has 4 GB) and the CC0 walls and
floors had no mipmaps at all, so they shimmered in motion.

This sets, in each texture's .import:
  compress/mode=2 (VRAM Compressed: BC1/BC3 on desktop, BC5 for normal maps), mipmaps/generate=true,
  compress/normal_map=1 for normal maps, detect_3d/compress_to=0 (nothing left to detect),
  compress/high_quality=true (BC7) for packed AO/roughness/metal maps: BC1 smears their three
  unrelated channels (25 dB PSNR at worst; 35 dB with BC7, at the memory of a normal map).
2D images (the app icon, UI art) keep their own settings.

  python3 tools/compress_textures.py          # rewrite what needs it, then reimport:
  $GODOT --headless --path . --editor --quit
  python3 tools/compress_textures.py --check  # exit 1 if any 3D texture is still lossless

tests/data/test_texture_imports.gd checks the same rule, so a new Meshy model caught out shows up.
"""
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Images drawn flat on screen keep lossless, unfiltered pixels.
FLAT = ("assets/icon.png", "assets/ui/", "assets/fonts/", "assets/store/")
# Normal maps by name (the CC0 sets the station builder loads), plus every image a glTF material
# plugs into its normalTexture slot (Meshy names some of those "Image_2").
NORMAL = re.compile(r"(normal|_nor_|nor_gl|nor_dx)", re.IGNORECASE)
PACKED = re.compile(r"(_arm_|_orm_)", re.IGNORECASE)


def gltf_normal_maps() -> set:
    """Paths (relative, without extension) of the images Godot extracted for normal slots."""
    found = set()
    for model in (ROOT / "assets").rglob("*.glb"):
        data = model.read_bytes()
        if len(data) < 20 or data[:4] != b"glTF":
            continue
        doc = json.loads(data[20 : 20 + struct.unpack_from("<I", data, 12)[0]])
        images, textures = doc.get("images", []), doc.get("textures", [])
        for mat in doc.get("materials", []):
            index = (mat.get("normalTexture") or {}).get("index")
            if index is None or index >= len(textures) or "source" not in textures[index]:
                continue
            source = textures[index]["source"]
            image = images[source] if source < len(images) else {}
            name = Path(image["uri"]).stem if "uri" in image else f"{model.stem}_{image.get('name', source)}"
            found.add(str((model.parent / name).relative_to(ROOT)))
    return found


GLTF_NORMALS: set = set()


def wanted(src: str) -> dict:
    want = {
        "compress/mode": "2",
        "mipmaps/generate": "true",
        "detect_3d/compress_to": "0",
    }
    if NORMAL.search(Path(src).name) or str(Path(src).with_suffix("")) in GLTF_NORMALS:
        want["compress/normal_map"] = "1"
    if PACKED.search(Path(src).name):
        want["compress/high_quality"] = "true"
    return want


def fix(path: Path, write: bool) -> bool:
    text = path.read_text()
    if 'importer="texture"' not in text:
        return False
    src = str(path.relative_to(ROOT))[: -len(".import")]
    if src.startswith(FLAT):
        return False
    lines = text.split("\n")
    changed = False
    in_params = False
    for i, line in enumerate(lines):
        if line.startswith("["):
            in_params = line.strip() == "[params]"
            continue
        if not in_params or "=" not in line:
            continue
        key, value = line.split("=", 1)
        want = wanted(src).get(key)
        if want is not None and value != want:
            lines[i] = f"{key}={want}"
            changed = True
    if changed and write:
        path.write_text("\n".join(lines))
    return changed


def main() -> int:
    check = "--check" in sys.argv
    GLTF_NORMALS.update(gltf_normal_maps())
    todo = [p for p in sorted((ROOT / "assets").rglob("*.import")) if fix(p, not check)]
    for p in todo:
        print(("lossless: " if check else "fixed: ") + str(p.relative_to(ROOT))[: -len(".import")])
    print(f"{len(todo)} texture(s) {'still lossless' if check else 'set to VRAM compressed + mipmaps'}")
    return 1 if check and todo else 0


if __name__ == "__main__":
    sys.exit(main())

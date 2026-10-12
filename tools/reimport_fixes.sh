#!/bin/bash
# Re-imports every model listed in data/asset_fixes.json. Run it after editing that file: Godot only
# re-imports a model when the .glb itself changes, so new scale/material fixes would be ignored.
cd "$(dirname "$0")/.." || exit 1
python3 - <<'PY'
import json, glob, os, pathlib
for res in json.load(open("data/asset_fixes.json")):
    path = res.replace("res://", "")
    name = os.path.basename(path)
    for f in glob.glob(f".godot/imported/{name}-*"):
        os.remove(f)
    pathlib.Path(path).touch()
PY
"$GODOT" --headless --path . --editor --quit 2>&1 | grep "meshy_post_import"

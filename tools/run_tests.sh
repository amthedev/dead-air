#!/bin/bash
# Runs the GUT suite headless. Imports first so new class_names are registered.
# Usage: tools/run_tests.sh [extra gut args, e.g. -gselect=test_power_grid]
cd "$(dirname "$0")/.." || exit 1
python3 tools/compress_textures.py > /dev/null   # new model textures: VRAM compressed + mipmaps
"$GODOT" --headless --path . --editor --quit > /dev/null 2>&1
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd "$@"

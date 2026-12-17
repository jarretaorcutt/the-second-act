#!/usr/bin/env bash
# Makes the generated art the engine needs as files: the icon (game/art/icon.png
# and icon.ico, from tools/make_icon.gd) and the boot splash (game/art/splash.png,
# the title's closed curtain as the game draws it, palette pass and all).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT=./tools/godot/Godot_v4.8-stable_win64_console.exe
ROOT="$(pwd -W 2>/dev/null || pwd)"
"$GODOT" --headless --path game --script "$ROOT/tools/make_icon.gd"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
OUT="$(cd "$TMP" && (pwd -W 2>/dev/null || pwd))"
"$GODOT" --path game --write-movie "$OUT/splash.png" --fixed-fps 30 --quit-after 4 -- --preview splash --windowed --mute >/dev/null
cp "$TMP/splash00000003.png" game/art/splash.png
echo "splash: art/splash.png"

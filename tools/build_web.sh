#!/usr/bin/env bash
# Builds the browser version of the game into build/web/ (index.html and its
# .wasm/.pck files). Same Godot as tools/build_windows.sh; the Web export
# templates must be installed next to the Windows ones, and ffmpeg on PATH.
#
# The web build is single-threaded, so it can't synthesize the sounds while
# playing the way the Windows build does on worker threads. This script renders
# every take once (--export-sounds), encodes them to Ogg Vorbis in
# game/audio/baked/ (git-ignored, left out of the Windows export) and the game
# loads those in the browser. No special server headers are needed.
#   tools/build_web.sh          build only
#   tools/build_web.sh serve    build, then serve it on http://localhost:8060
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
godot="${GODOT:-$root/tools/godot/Godot_v4.8-stable_win64_console.exe}"
out="$root/build/web"
wav="$root/build/sounds-wav"
baked="$root/game/audio/baked"
rm -rf "$out" "$wav" "$baked"
mkdir -p "$out" "$wav" "$baked"
"$godot" --headless --path "$root/game" --import
"$godot" --headless --path "$root/game" res://scenes/encounter/house.tscn -- --mute --export-sounds "$wav"
for f in "$wav"/*.wav; do
  ffmpeg -loglevel error -y -i "$f" -c:a libvorbis -q:a 4 "$baked/$(basename "${f%.wav}").ogg"
done
echo "Baked $(ls "$baked" | wc -l) sounds ($(du -sh "$baked" | cut -f1))"
"$godot" --headless --path "$root/game" --import
"$godot" --headless --path "$root/game" --export-release "Web" "$out/index.html"
ls -l "$out"
if [ "${1:-}" = "serve" ]; then
  cd "$out" && python -m http.server 8060
fi

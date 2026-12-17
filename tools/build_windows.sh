#!/usr/bin/env bash
# Builds the Windows version of the game and zips it for players:
#   build/windows/TheSecondAct/            the exe, README.txt and legal/
#   build/TheSecondAct-demo-windows.zip
# Needs Godot 4.8 in tools/godot/ with its export templates installed (in
# self-contained mode they live in tools/godot/editor_data/export_templates/).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
godot="$root/tools/godot/Godot_v4.8-stable_win64_console.exe"
out="$root/build/windows/TheSecondAct"
mkdir -p "$out/legal"
"$godot" --headless --path "$root/game" --import
"$godot" --headless --path "$root/game" --export-release "Windows Desktop" "$out/TheSecondAct.exe"
cp "$root/packaging/README.txt" "$out/README.txt"
cp "$root/game/legal/"*.txt "$out/legal/"
cd "$root/build/windows"
powershell -NoProfile -Command "Compress-Archive -Path TheSecondAct -DestinationPath ../TheSecondAct-demo-windows.zip -Force"
ls -l "$out" "$root/build/TheSecondAct-demo-windows.zip"

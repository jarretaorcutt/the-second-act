#!/usr/bin/env bash
# Records the one-minute trailer (house.gd --trailer) in landscape and portrait
# and encodes both to 1080p MP4s in renders/. Needs ffmpeg on the PATH.
#
#   tools/record_trailer.sh [seed] [seconds]     defaults: seed 7, 60 seconds
#
# The fight is real, so the seed decides how it goes; seed 7 runs just under a
# minute with every spell in the trailer list. The end card is held (or cut) to
# the length asked for.
set -euo pipefail
cd "$(dirname "$0")/.."
SEED="${1:-7}"
LEN="${2:-60}"
GODOT=./tools/godot/Godot_v4.8-stable_win64_console.exe
RAW=renders/raw
mkdir -p "$RAW"
# Godot runs from game/, so it gets the movie path whole.
MOVIES="$(cd "$RAW" && (pwd -W 2>/dev/null || pwd))"

"$GODOT" --path game --write-movie "$MOVIES/trailer_landscape.avi" --fixed-fps 30 -- --trailer --seed "$SEED"

# Movie Maker records at the project's viewport size, so portrait needs a
# temporary settings override. It is moved out of the project again on exit.
trap 'if [ -f game/override.cfg ]; then mv -f game/override.cfg "$RAW/override.cfg"; fi' EXIT
printf '[display]\n\nwindow/size/viewport_width=540\nwindow/size/viewport_height=960\nwindow/size/window_width_override=540\nwindow/size/window_height_override=960\n' > game/override.cfg
"$GODOT" --path game --write-movie "$MOVIES/trailer_portrait.avi" --fixed-fps 30 -- --trailer --portrait --seed "$SEED"
mv -f game/override.cfg "$RAW/override.cfg"

# Whole-pixel 2x scale, a short fade in and out, exactly $LEN seconds.
encode() {
	local out
	out=$(awk "BEGIN { print $LEN - 0.8 }")
	ffmpeg -v error -y -i "$RAW/trailer_$1.avi" \
		-vf "tpad=stop_mode=clone:stop_duration=$LEN,scale=$2:flags=neighbor,fade=t=in:st=0:d=0.5,fade=t=out:st=$out:d=0.8" \
		-af "apad,afade=t=in:st=0:d=0.3,afade=t=out:st=$out:d=0.8" \
		-t "$LEN" -r 30 -c:v libx264 -preset slow -crf 22 -pix_fmt yuv420p \
		-c:a aac -b:a 160k -movflags +faststart "renders/the-second-act-trailer-$1.mp4"
}
encode landscape 1920:1080
encode portrait 1080:1920
ls -l renders/the-second-act-trailer-*.mp4

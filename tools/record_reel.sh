#!/usr/bin/env bash
# Records the one-minute release video (--reel, campaign/reel.gd) in landscape
# and portrait and encodes both to 1080p MP4s in renders/. Needs ffmpeg on the
# PATH. The game plays itself: the curtain goes up on Carcosa, chapter I is
# played up close, the other five chapters cut in mid-fight, then the curtain
# call and the end card. The sound is the game's own; there is no voice, so
# there is room to talk over it.
#
#   tools/record_reel.sh [seconds]     default: 60
set -euo pipefail
cd "$(dirname "$0")/.."
LEN="${1:-60}"
GODOT=./tools/godot/Godot_v4.8-stable_win64_console.exe
RAW=renders/raw
mkdir -p "$RAW"
MOVIES="$(cd "$RAW" && (pwd -W 2>/dev/null || pwd))"

"$GODOT" --path game --write-movie "$MOVIES/reel_landscape.avi" --fixed-fps 30 -- --reel --windowed

# Movie Maker records at the project's viewport size, so portrait needs a
# temporary settings override. It is moved out of the project again on exit.
trap 'if [ -f game/override.cfg ]; then mv -f game/override.cfg "$RAW/override.cfg"; fi' EXIT
printf '[display]\n\nwindow/size/viewport_width=540\nwindow/size/viewport_height=960\nwindow/size/window_width_override=540\nwindow/size/window_height_override=960\n' > game/override.cfg
"$GODOT" --path game --write-movie "$MOVIES/reel_portrait.avi" --fixed-fps 30 -- --reel --portrait --windowed
mv -f game/override.cfg "$RAW/override.cfg"

# Whole-pixel 2x scale, a short fade in and out, exactly $LEN seconds (the end
# card is held if the run comes in short).
encode() {
	local out
	out=$(awk "BEGIN { print $LEN - 0.8 }")
	ffmpeg -v error -y -i "$RAW/reel_$1.avi" \
		-vf "tpad=stop_mode=clone:stop_duration=$LEN,scale=$2:flags=neighbor,fade=t=in:st=0:d=0.4,fade=t=out:st=$out:d=0.8" \
		-af "apad,afade=t=in:st=0:d=0.3,afade=t=out:st=$out:d=0.8" \
		-t "$LEN" -r 30 -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p \
		-c:a aac -b:a 192k -movflags +faststart "renders/the-second-act-release-$1.mp4"
}
encode landscape 1920:1080
encode portrait 1080:1920
ls -l renders/the-second-act-release-*.mp4

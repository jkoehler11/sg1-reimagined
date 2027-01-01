#!/bin/sh
# A run off the screen with a scripted player: run-test.sh OUTPUT_DIR [player start] [WIDTHxHEIGHT]   (SG1_QUALITY=0 to 3 sets the graphics, SG1_MAP the map, SG1_TIME the longest time)
cd "$(dirname "$0")/.." && mkdir -p "$1" && S="${3:-1280x720}" && SG1_TEST="$1" SG1_START="${2:-0}" timeout -k 3 ${SG1_TIME:-50} gamescope --backend headless -W "${S%x*}" -H "${S#*x}" -r 200 -- \
	./engine/Godot_v4.8-stable_linux.x86_64 --path prototype --audio-driver Dummy --resolution "$S" > "$1/log.txt" 2>&1 < /dev/null
grep -E "SCRIPT|ERROR|^ +at:|floor|ran |Jaffa|clip|crystal|health|collision|graphics card|frames|materials|no large|paused|objective|done|kills|drove|walkways|leads|path to|piece|car |fight|not ready" "$1/log.txt" | grep -v leaked | uniq | head -${LINES_:-40}

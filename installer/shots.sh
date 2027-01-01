#!/bin/bash
# Takes the pictures of the setup in the game itself, off the screen: installer/shots.sh DIR [NAME...]. They go to DIR; the good ones, made smaller, belong into installer/public/shots, with their words in src/shots.ts.
# Each scene is filmed by the game's own cameras, one picture for each (brief_test.gd); land is seen from the places in SPOTS (hills_test.gd).
set -u
out=$(mkdir -p "$1" && cd "$1" && pwd); shift
root=$(cd "$(dirname "$0")/.." && pwd)
# The game runs from a copy whose screen draws nothing, so that no captions, bars or hints are in the pictures.
copy=$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/sg1-shots.XXXX"); trap 'rm -rf "$copy"' EXIT
cp -r "$root/prototype" "$copy/"
for d in content engine .venv assets; do [ -e "$root/$d" ] && ln -s "$root/$d" "$copy/$d"; done
sed -i 's/^func _draw() -> void:$/&\n\treturn/' "$copy/prototype/screen.gd"
cd "$copy/prototype"
export SG1_QUALITY=3
take() { # name, time, variables...
	local name=$1; shift
	[ ${#want[@]} -gt 0 ] && [[ " ${want[*]} " != *" $name "* ]] && return
	env "$@" LINES_=4 ./guard.sh ./run-test.sh "$out/$name" 0 2560x1440 || exit
}
want=("$@")
take briefing SG1_MAP=BRIEFING SG1_TIME=100
take prologue SG1_MAP=PROLOGUE SG1_TIME=100
take ships SG1_MAP=PROLOGUE SG1_SHIPS=1 SG1_TIME=90
take gate SG1_MAP=MainMenu SG1_TITLE=1 SG1_GATE=side SG1_TIME=60
take kheb SG1_MAP=KHEB SG1_TIME=80
take sos SG1_MAP=SOS SG1_TIME=80
take finale SG1_MAP=FINALE SG1_TIME=80
take swarm SG1_MAP=M01A SG1_SWARM=1 SG1_TIME=80
for map in M02A M04A M07A M08A M12A M13A M16A; do
	# From where the player begins, a man's height up, in four directions
	python3 - "../content/$map/actors.json" "$out/$map.json" <<-'END'
		import json, math, sys
		a = json.load(open(sys.argv[1]))
		a = a if isinstance(a, list) else list(a.get("actors", a).values()) if isinstance(a.get("actors", a), dict) else a["actors"]
		p = next(x["properties"] for x in a if isinstance(x, dict) and "PlayerStart" in str(x.get("class", "")))
		x, y, z = (v * 0.01 for v in p["Location"])
		turn = p.get("Rotation", [0, 0, 0])[1] / 65536 * 2 * math.pi
		json.dump([[x, z + 1.0, y, turn + k * math.pi / 2, 0.04] for k in range(4)], open(sys.argv[2], "w"))
	END
	take "$map" SG1_MAP="$map" SG1_HILLS="$out/$map.json" SG1_TIME=80
done

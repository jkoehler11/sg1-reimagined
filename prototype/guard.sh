#!/bin/bash
# guard.sh CMD...: runs one test, but never beside a virtual machine, while someone plays, or with little memory left. It stops only what it started: everything in the
# session it opens, because timeout and gamescope make process groups of their own. GUARD_LOW (MB) is for trying it out.
low=${GUARD_LOW:-4000}
left() { awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo; }
machine() { pgrep -x 'qemu-system-.*' >/dev/null; }              # the name of the program, not any command line that mentions it
played() { pgrep -a Godot_v4 | grep -E -e "--path (.*/)?prototype( |\$)" | grep -qvE "audio-driver Dummy|write-movie|headless"; }      # play.sh and the setup; tests are silent
machine && { echo "GUARD: a virtual machine is running, not started"; exit 75; }
played && { echo "GUARD: the game is being played, not started"; exit 75; }
[ "$(left)" -lt 7000 ] && { echo "GUARD: only $(left) MB free, not started"; exit 75; }
setsid "$@" & p=$!
trap 'pkill -TERM -s $p; sleep 1; pkill -KILL -s $p' INT TERM
while kill -0 $p 2>/dev/null; do
	why=; machine && why="a virtual machine started"; played && why="someone plays"; [ "$(left)" -lt "$low" ] && why="only $(left) MB free"
	if [ -n "$why" ]; then
		echo "GUARD: stopped, $why"
		pkill -TERM -s $p; sleep 1; pkill -KILL -s $p
		exit 75
	fi
	sleep 0.5
done
wait $p

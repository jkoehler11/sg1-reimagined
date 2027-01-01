#!/bin/sh
# Lets the engine read every script and prints what it does not like.
cd "$(dirname "$0")"
for f in *.gd; do ( timeout 40 ../engine/Godot_v4.8-stable_linux.x86_64 --headless --path . --check-only --script "$f" 2>&1 | grep -A1 -E "SCRIPT ERROR|Parse Error" | sed "s/^/$f: /" ) & done; wait

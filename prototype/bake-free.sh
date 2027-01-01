#!/bin/sh
# Packs what tools/fetch_free.py fetched. Needed once.
cd "$(dirname "$0")" && ../engine/Godot_v4.8-stable_linux.x86_64 --headless --path . --script bake_free.gd

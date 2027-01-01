#!/bin/sh
# Packs all large pictures for the graphics card. Needed once, and again after a picture was changed (only that one is done then).
cd "$(dirname "$0")" && exec ../engine/Godot_v4.8-stable_linux.x86_64 --headless --path . --script bake_pictures.gd

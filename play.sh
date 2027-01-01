#!/bin/sh
# Starts the game in a window.
cd "$(dirname "$0")" && exec ./engine/Godot_v4.8-stable_linux.x86_64 --path prototype "$@"

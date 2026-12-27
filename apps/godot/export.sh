#!/bin/sh
# Exports the test for the browser and as a program for Linux and Windows
cd "$(dirname "$0")" && for target in Web Linux Windows; do ~/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64 --headless --path . --export-release $target 2>&1 | grep -iE "error|fail"; done
# What the browser gets once the game runs
~/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64 --headless --path . --script tools/sound/pack.gd -- build/web/sounds.pck 2>&1 | grep -iE "error|fail"
# The page loads this for those who talk to others
bun tools/voice/build.ts build/web
# And these, for the first picture to be there much sooner
bun tools/shaders/build.ts build/web

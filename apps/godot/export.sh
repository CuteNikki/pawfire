#!/bin/sh
# Exports the game for the browser and as a program for Linux and Windows
cd "$(dirname "$0")" || exit 1
GODOT="$HOME/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64"
for target in Web Linux Windows; do "$GODOT" --headless --path . --export-release $target 2>&1 | grep -iE "error|fail"; done
# What the browser gets once the game runs
"$GODOT" --headless --path . --script tools/sound/pack.gd -- build/web/sounds.pck 2>&1 | grep -iE "error|fail"
# The page loads this for those who talk to others
bun tools/voice/build.ts build/web
# And these, for the first picture to be there much sooner
bun tools/shaders/build.ts build/web
# A program reads from its own file for as long as it runs, so whoever plays with it needs theirs to stay: each one has its own
version=$(git rev-parse --short HEAD)
for system in linux windows; do
  mkdir -p "build/programs/$system-$version" && cp -f build/$system/* "build/programs/$system-$version/"
done
ln -sfn "linux-$version" build/programs/linux
# Older ones go, but for any that still runs
for old in build/programs/*-*; do
  case "$old" in *"-$version") continue ;; esac
  ls -l /proc/[0-9]*/exe 2>/dev/null | grep -q "/$old/" || rm -r "$old"
done

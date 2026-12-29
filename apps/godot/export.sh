#!/bin/sh
# Exports the game for the browser and as a program for Linux and Windows
cd "$(dirname "$0")" || exit 1
# Which build it is, for the page and the game: how many changes there were, and the last one, with a + if there's more than that
export PAWFIRE_BUILD="$(git rev-list --count HEAD) $(git describe --always --dirty=+ --exclude='*')"
GODOT="$HOME/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64"
# Made next to the one that others may be playing, which only changes once everything is there
next=build/next
rm -rf "$next"
mkdir -p "$next"
"$GODOT" --headless --path . --export-release Web "$next/index.html" 2>&1 | grep -iE "error|fail"
# What the browser gets once the game runs
"$GODOT" --headless --path . --script tools/pack.gd -- "$next" 2>&1 | grep -iE "error|fail"
# The page loads this for those who talk to others
bun tools/voice/build.ts "$next"
# And these, for the first picture to be there much sooner
bun tools/shaders/build.ts "$next"
bun tools/publish.ts "$next" build/web || echo "build/web is still the one from before"
rm -rf "$next"
# A program reads from its own file for as long as it runs, so whoever plays with it needs theirs to stay: each one has its own
version=$(date +%m%d-%H%M%S)
mkdir -p "build/programs/linux-$version" "build/programs/windows-$version"
"$GODOT" --headless --path . --export-release Linux "build/programs/linux-$version/pawfire-test.x86_64" 2>&1 | grep -iE "error|fail"
"$GODOT" --headless --path . --export-release Windows "build/programs/windows-$version/pawfire-test.exe" 2>&1 | grep -iE "error|fail"
runs() { ls -l /proc/[0-9]*/exe 2>/dev/null | grep -q "/build/$1/"; }
# Where to start the newest one: build/linux and build/windows
for system in linux windows; do
  ln -sfn "$system-$version" "build/programs/$system"
  if [ ! -L "build/$system" ] && [ -d "build/$system" ]; then
    if runs "$system"; then echo "build/$system still runs: the new one is in build/programs/$system" && continue; fi
    rm -r "build/$system"
  fi
  ln -sfn "programs/$system" "build/$system"
done
# Older ones go, but for any that still runs
for old in build/programs/*-*; do
  case "$old" in *"-$version") continue ;; esac
  runs "${old#build/}" || rm -r "$old"
done
# Last, to be seen: whether what browsers compile beforehand is from these shaders
bun tools/shaders/check.ts || true

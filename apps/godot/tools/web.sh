#!/bin/sh
# GODOT=<godot> tools/web.sh build/next build/web: makes the version for browsers in the first folder, and puts it into the second one once
# everything is there, as others may be playing it. With only one folder, it stays in that. PAWFIRE_BUILD says which build it is.
cd "$(dirname "$0")/.." || exit 1
next=$1
to=${2:-$1}
rm -rf "$next"
mkdir -p "$next"
"$GODOT" --headless --path . --export-release Web "$next/index.html" 2>&1 | grep -iE "error|fail"
# What the browser gets once the game runs
"$GODOT" --headless --path . --script tools/pack.gd -- "$next" 2>&1 | grep -iE "error|fail"
# The page loads this for those who talk to others
bun tools/voice/build.ts "$next"
# And these, for the first picture to be there much sooner
bun tools/shaders/build.ts "$next"
if ! bun tools/publish.ts "$next" "$to"; then
  echo "$to is still the one from before"
  exit 1
fi
[ "$next" = "$to" ] || rm -rf "$next"

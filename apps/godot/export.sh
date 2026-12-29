#!/bin/sh
# Exports the game for the browser and as a program for Linux and Windows
cd "$(dirname "$0")" || exit 1
# Which build it is, for the page and the game: how many changes there were, and the last one, with a + if there's more than that
export PAWFIRE_BUILD="$(git rev-list --count HEAD) $(git describe --always --dirty=+ --exclude='*')"
GODOT="$HOME/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64"
# Nobody gets a version that may freeze: see tools/shaders/prove.ts
[ -n "$UNPROVEN" ] || bun tools/shaders/proven.ts || exit 1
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
# Vulkan's shaders are only translated beforehand if there's a graphics card, so without a desktop that nobody sees the first start takes
# much longer. They come out of materials, which are only made for that.
"$GODOT" --headless --path . --script tools/shaders/baked.gd 2>&1 | grep -iE "error|fail"
program() {
  # Godot would leave out all it has translated for another system, or before one of them changed
  rm -rf .godot/exported
  if command -v kwin_wayland > /dev/null; then tools/hidden.sh "$GODOT" --display-driver wayland --audio-driver Dummy --path . --export-release "$1" "$2"
  else "$GODOT" --headless --path . --export-release "$1" "$2"; fi 2>&1 | grep -iE "error|fail"
  shaders=$(grep -aoE "SceneForwardMobileShaderRD/[0-9a-f]+/[0-9a-f]+\.vulkan" "$2" | sort -u | wc -l)
  [ "$shaders" -ge "$(ls made/baked | wc -l)" ] || echo "$2 only has $shaders shaders for Vulkan"
}
program Linux "build/programs/linux-$version/pawfire-test.x86_64"
program Windows "build/programs/windows-$version/pawfire-test.exe"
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

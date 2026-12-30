#!/bin/sh
# Exports the game for the browser and as a program for Linux and Windows, and for Macs once tools/mac/template.sh was run
cd "$(dirname "$0")" || exit 1
# Which build it is, for the page and the game: how many changes there were, and the last one, with a + if there's more than that
export PAWFIRE_BUILD="$(git rev-list --count HEAD) $(git describe --always --dirty=+ --exclude='*')"
# What's in a program besides the game, which an update can't bring
export PAWFIRE_NEEDS="$(bun tools/needs.ts)"
GODOT="$HOME/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64"
# Nobody gets a version that may freeze: see tools/shaders/prove.ts
[ -n "$UNPROVEN" ] || bun tools/shaders/proven.ts || exit 1
GODOT="$GODOT" tools/web.sh build/next build/web || exit 1
# A program reads from its own file for as long as it runs, so whoever plays with it needs theirs to stay: each one has its own
version=$(date +%m%d-%H%M%S)
systems="linux windows"
[ -f build/templates/macos.zip ] && systems="$systems macos"
for system in $systems; do mkdir -p "build/programs/$system-$version"; done
# Vulkan's shaders are only translated beforehand if there's a graphics card, so without a desktop that nobody sees the first start takes
# much longer. They come out of materials, which are only made for that.
"$GODOT" --headless --path . --script tools/shaders/baked.gd 2>&1 | grep -iE "error|fail"
program() {
  # Godot would leave out all it has translated for another system, or before one of them changed
  rm -rf .godot/exported
  if command -v kwin_wayland > /dev/null; then tools/hidden.sh "$GODOT" --display-driver wayland --audio-driver Dummy --path . --export-release "$1" "$2"
  else "$GODOT" --headless --path . --export-release "$1" "$2"; fi 2>&1 | grep -iE "error|fail"
  # Macs draw with Metal, whose shaders Godot only translates beforehand when it runs on a Mac itself
  [ "$1" != macOS ] || return
  shaders=$(grep -aoE "SceneForwardMobileShaderRD/[0-9a-f]+/[0-9a-f]+\.vulkan" "$2" | sort -u | wc -l)
  [ "$shaders" -ge "$(ls made/baked | wc -l)" ] || echo "$2 only has $shaders shaders for Vulkan"
}
# Whoever is blocked or far away would get everyone's voice without it: the first versions of the plugin don't have that yet
for plugin in addons/godot-livekit/bin/libgodot-livekit.*; do
  grep -aq set_track_subscription_permissions "$plugin" || { echo "ATTENTION: $plugin can't choose who gets a voice, see PLAN.md" && exit 1; }
done
program Linux "build/programs/linux-$version/Pawfire.x86_64"
program Windows "build/programs/windows-$version/Pawfire.exe"
if [ "$systems" != "linux windows" ]; then
  program macOS "build/programs/macos-$version/Pawfire.app"
  # The others don't have to wait for that one
  bun tools/mac/check.ts "build/programs/macos-$version/Pawfire.app" || { rm -r "build/programs/macos-$version" && systems="linux windows"; }
fi
runs() { ls -l /proc/[0-9]*/exe 2>/dev/null | grep -q "/build/$1/"; }
# Where to start the newest one: build/linux, build/windows and build/macos
for system in $systems; do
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

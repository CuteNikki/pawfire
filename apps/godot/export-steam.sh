#!/bin/sh
# Exports the game for Steam, for Linux and Windows, into build/steam. It's the same game as the programs of export.sh, but talks to
# Steam, and leaves it to Steam to bring newer versions. tools/steam/README.md says how they get there.
cd "$(dirname "$0")" || exit 1
export PAWFIRE_BUILD="$(git rev-list --count HEAD) $(git describe --always --dirty=+ --exclude='*')"
export GODOT="${GODOT:-$HOME/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64}"
# Without it, boot/updates.gd has nothing to go by either
unset PAWFIRE_NEEDS
[ -n "$UNPROVEN" ] || bun tools/shaders/proven.ts || exit 1
tools/steam/library.sh || exit 1
grep -aq set_track_subscription_permissions addons/godot-livekit/bin/libgodot-livekit.linux.x86_64.so && grep -aq set_track_subscription_permissions addons/godot-livekit/bin/libgodot-livekit.windows.x86_64.dll ||
  { echo "ATTENTION: the voice plugin can't choose who gets a voice, see PLAN.md" && exit 1; }
"$GODOT" --headless --path . --script tools/shaders/baked.gd 2>&1 | grep -iE "error|fail"
rm -rf build/steam/linux build/steam/windows
mkdir -p build/steam/linux build/steam/windows
tools/program.sh "Steam Linux" build/steam/linux/Pawfire.x86_64
tools/program.sh "Steam Windows" build/steam/windows/Pawfire.exe
"$GODOT" --headless --path . --script tools/licenses/licenses.gd -- "$PWD/build/steam/Licenses.txt" > /dev/null 2>&1
[ -s build/steam/Licenses.txt ] || { echo "The licenses are missing" && exit 1; }
for system in linux windows; do
  { cat build/steam/Licenses.txt && printf '\n\n%s\n\nGodotSteam, for Steam\n\n' "$(printf '%080d' 0 | tr 0 -)" && cat tools/steam/library/license.md; } > "build/steam/$system/Licenses.txt"
  cp ../web/legal/credits.md "build/steam/$system/Credits.txt"
done
rm build/steam/Licenses.txt
# What must be there for Steam, and what only the others have
for file in linux/Pawfire.x86_64 linux/libsteam_api.so linux/libgodotsteam.linux.template_release.x86_64.so windows/Pawfire.exe windows/steam_api64.dll windows/libgodotsteam.windows.template_release.x86_64.dll; do
  [ -s "build/steam/$file" ] || { echo "ATTENTION: $file is missing" && exit 1; }
done
[ "$(bun -p 'require("./tools/steam/app.json").app')" != 480 ] || echo "It still has the number of Steam's own test app: see tools/steam/README.md"
du -sh build/steam/linux build/steam/windows

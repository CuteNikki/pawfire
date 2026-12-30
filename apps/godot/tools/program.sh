#!/bin/sh
# GODOT=<godot> tools/program.sh PRESET FILE: exports one of the programs, and says what went wrong. For export.sh and export-steam.sh.
cd "$(dirname "$0")/.." || exit 1
# Godot would leave out all it has translated for another system, or before one of them changed
rm -rf .godot/exported
if command -v kwin_wayland > /dev/null; then tools/hidden.sh "$GODOT" --display-driver wayland --audio-driver Dummy --path . --export-release "$1" "$2"
else "$GODOT" --headless --path . --export-release "$1" "$2"; fi 2>&1 | grep -iE "error|fail"
# Macs draw with Metal, whose shaders Godot only translates beforehand when it runs on a Mac itself
[ "$1" != macOS ] || exit 0
shaders=$(grep -aoE "SceneForwardMobileShaderRD/[0-9a-f]+/[0-9a-f]+\.vulkan" "$2" | sort -u | wc -l)
[ "$shaders" -ge "$(ls made/baked | wc -l)" ] || echo "$2 only has $shaders shaders for Vulkan"

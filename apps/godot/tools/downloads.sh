#!/bin/sh
# tools/downloads.sh FOLDER: packs the programs that export.sh has made for the website's downloads, for release.ts:
# pawfire-linux.tar.gz and pawfire-windows.zip, each with a folder that has everything in it.
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-$HOME/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64}
out=$(realpath "${1:?Where to}") || exit 1
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
"$GODOT" --headless --path . --script tools/licenses/licenses.gd -- "$work/Licenses.txt" > /dev/null 2>&1
[ -s "$work/Licenses.txt" ] || { echo "The licenses are missing" && exit 1; }
for system in linux windows; do
  mkdir -p "$work/$system/Pawfire"
  cp "build/$system"/* "$work/$system/Pawfire/" || exit 1
  cp "$work/Licenses.txt" "$work/$system/Pawfire/Licenses.txt"
  cp ../web/legal/credits.md "$work/$system/Pawfire/Credits.txt"
done
tar -C "$work/linux" --owner=0 --group=0 --numeric-owner -czf "$out/pawfire-linux.tar.gz" Pawfire &
(cd "$work/windows" && zip -qr ../windows.zip Pawfire) &
wait
mv "$work/windows.zip" "$out/pawfire-windows.zip"

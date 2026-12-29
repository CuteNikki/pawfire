#!/bin/sh
# tools/downloads.sh: packs the programs that export.sh has made for a release at GitHub, where the website's downloads come from:
# build/downloads/pawfire-linux.tar.gz and build/downloads/pawfire-windows.zip, each with a folder that has everything in it.
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-$HOME/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64}
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
rm -rf build/downloads
mkdir -p build/downloads
"$GODOT" --headless --path . --script tools/licenses/licenses.gd -- "$work/Licenses.txt" > /dev/null 2>&1
[ -s "$work/Licenses.txt" ] || { echo "The licenses are missing" && exit 1; }
for system in linux windows; do
  mkdir -p "$work/$system/Pawfire"
  cp "build/$system"/* "$work/$system/Pawfire/" || exit 1
  cp "$work/Licenses.txt" "$work/$system/Pawfire/Licenses.txt"
  cp ../web/legal/credits.md "$work/$system/Pawfire/Credits.txt"
done
tar -C "$work/linux" --owner=0 --group=0 --numeric-owner -czf build/downloads/pawfire-linux.tar.gz Pawfire &
(cd "$work/windows" && zip -qr ../windows.zip Pawfire) &
wait
mv "$work/windows.zip" build/downloads/pawfire-windows.zip
ls -l build/downloads

#!/bin/sh
# tools/downloads.sh FOLDER: packs the programs that export.sh has made for the website's downloads, for release.ts:
# pawfire-linux.tar.gz and pawfire-windows.zip, each with a folder that has everything in it, and pawfire-macos.zip if there's one for Macs.
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-$HOME/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64}
out=$(realpath "${1:?Where to}") || exit 1
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
"$GODOT" --headless --path . --script tools/licenses/licenses.gd -- "$work/Licenses.txt" > /dev/null 2>&1
[ -s "$work/Licenses.txt" ] || { echo "The licenses are missing" && exit 1; }
systems="linux windows"
[ -e build/macos/Pawfire.app ] && systems="$systems macos"
for system in $systems; do
  mkdir -p "$work/$system/Pawfire"
  cp -R "build/$system"/* "$work/$system/Pawfire/" || exit 1
  cp "$work/Licenses.txt" "$work/$system/Pawfire/Licenses.txt"
  cp ../web/legal/credits.md "$work/$system/Pawfire/Credits.txt"
done
tar -C "$work/linux" --owner=0 --group=0 --numeric-owner -czf "$out/pawfire-linux.tar.gz" Pawfire &
(cd "$work/windows" && zip -qr ../windows.zip Pawfire) &
if [ -d "$work/macos" ]; then
  cp tools/mac/opening.txt "$work/macos/Pawfire/How to open it.txt"
  (cd "$work/macos" && zip -qry ../macos.zip Pawfire)
  # As it comes out of there again
  mkdir "$work/again" && unzip -q "$work/macos.zip" -d "$work/again" && bun tools/mac/check.ts "$work/again/Pawfire/Pawfire.app" || exit 1
  mv "$work/macos.zip" "$out/pawfire-macos.zip"
fi
wait
mv "$work/windows.zip" "$out/pawfire-windows.zip"

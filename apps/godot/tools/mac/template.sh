#!/bin/sh
# tools/mac/template.sh: gets what Godot needs to make the program for Macs, into build/templates/macos.zip, where export_presets.cfg
# looks for it. It's only in Godot's download with those for all systems, which are 1.3 GB, so that goes again after it's been checked.
cd "$(dirname "$0")/../.." || exit 1
VERSION=4.8-stable
FROM="https://github.com/godotengine/godot/releases/download/$VERSION"
ALL="Godot_v${VERSION}_export_templates.tpz"
[ -f build/templates/macos.zip ] && exit 0
mkdir -p build/templates && work=$(mktemp -d build/templates/work-XXXXXX) || exit 1
trap 'rm -rf "$work"' EXIT
curl -fL --no-progress-meter -o "$work/SHA512-SUMS.txt" "$FROM/SHA512-SUMS.txt" && curl -fL --no-progress-meter -o "$work/$ALL" "$FROM/$ALL" || exit 1
(cd "$work" && grep -F "  $ALL" SHA512-SUMS.txt | sha512sum --strict -c -) || exit 1
unzip -qj "$work/$ALL" templates/macos.zip -d "$work" && mv "$work/macos.zip" build/templates/macos.zip

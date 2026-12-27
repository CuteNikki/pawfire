#!/bin/sh
# Converts everything made by hand once more: tools/bakery/things.sh
cd "$(dirname "$0")/../.." || exit 1
GODOT="${GODOT:-$HOME/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64}"
bun tools/bakery/things.ts && bun tools/bakery/pictures.ts && bun tools/bakery/signs.ts || exit 1
# As small as it gets, which only takes longer here
printf '[compression]\nformats/zstd/compression_level=19\nformats/zstd/long_distance_matching=true\nformats/zstd/window_log_size=24\n' > override.cfg
"$GODOT" --headless --path . --script tools/bakery/things.gd
rm override.cfg

#!/bin/sh
# Makes the music of the game: PYTHON=... sh tools/music/make.sh. It needs Python with numpy and scipy, ffmpeg and bsdtar.
# The same music comes out every time.
cd "$(dirname "$0")/../.." || exit 1
HERE="$PWD/tools/music"
mkdir -p build/music && cd build/music || exit 1
export PYTHONPATH="$HERE" PYTHONDONTWRITEBYTECODE=1
PYTHON="${PYTHON:-python3}"
[ -d fetched/guitar ] || "$PYTHON" "$HERE/get.py" || exit 1
[ -f notes.json ] || "$PYTHON" "$HERE/notes.py" || exit 1
for piece in home sunrise nightfall snow; do "$PYTHON" "$HERE/songs.py" $piece & done
wait
cd ../.. && "$HOME/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64" --headless --path . --script tools/bakery/music.gd

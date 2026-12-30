#!/bin/sh
# tools/voice/plugin.sh FOLDER: takes the voice plugin's files for programs out of whatever was unpacked into FOLDER, from a release of
# NodotProject/godot-livekit or its builds at GitHub, to addons/godot-livekit/bin. Those for the two kinds of Macs become one each, as
# Godot puts everything for a Mac into the same folder, where they'd replace each other: `macos` in godot-livekit.gdextension.
cd "$(dirname "$0")/../../addons/godot-livekit" || exit 1
from=$(cd "$OLDPWD" && realpath "${1:?From where}") || exit 1
mkdir -p bin
one() { find "$from" -type f -path "*$1" -print -quit; }
for file in libgodot-livekit.linux.x86_64.so liblivekit.so liblivekit_ffi.so libgodot-livekit.windows.x86_64.dll livekit.dll livekit_ffi.dll; do
  case "$file" in liblivekit*) found=$(one "/bin/$file") ;; *) found=$(one "/$file") ;; esac
  [ -z "$found" ] || cp "$found" "bin/$file" || exit 1
done
both() {
  arm=$(one "$2") && intel=$(one "$3")
  if [ -z "$arm" ] || [ -z "$intel" ]; then echo "No $1 for both kinds of Macs" && return; fi
  llvm-lipo -create "$arm" "$intel" -output "bin/$1" || exit 1
}
both libgodot-livekit.macos.dylib /libgodot-livekit.macos.arm64.dylib /libgodot-livekit.macos.x86_64.dylib
both liblivekit.dylib /macos-arm64/liblivekit.dylib /macos-x86_64/liblivekit.dylib
both liblivekit_ffi.dylib /macos-arm64/liblivekit_ffi.dylib /macos-x86_64/liblivekit_ffi.dylib
ls -l bin

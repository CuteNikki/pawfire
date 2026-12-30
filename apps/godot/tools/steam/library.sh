#!/bin/sh
# tools/steam/library.sh: gets GodotSteam, which connects the game to Steam, into tools/steam/library, unless it's there already.
# What it needs from Valve comes with it: the one file for each system that may go along with a game, but not into a public
# repository (https://partner.steamgames.com/documentation/sdk_access_agreement, 1.1), so git doesn't get to see any of it.
cd "$(dirname "$0")" || exit 1
VERSION=4.24
# There's nothing at its makers to compare it with, so it's what this one was when it was looked at
HASH=d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7
FROM="https://codeberg.org/godotsteam/godotsteam/releases/download/v$VERSION-gde/godotsteam-$VERSION-gdextension-plugin-4.4.zip"
[ "$(cat library/version 2>/dev/null)" = "$VERSION" ] && exit 0
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
curl -sfL -o "$work/plugin.zip" "$FROM" || { echo "GodotSteam can't be loaded from $FROM" && exit 1; }
echo "$HASH  $work/plugin.zip" | sha256sum -c --quiet || { echo "That isn't the GodotSteam that was looked at" && exit 1; }
rm -rf library
mkdir library
# Only these, without any folders of theirs
unzip -qj "$work/plugin.zip" 'addons/godotsteam/license.md' \
  'addons/godotsteam/linux64/libgodotsteam.linux.template_release.x86_64.so' 'addons/godotsteam/linux64/libsteam_api.so' \
  'addons/godotsteam/win64/libgodotsteam.windows.template_release.x86_64.dll' 'addons/godotsteam/win64/steam_api64.dll' -d library || exit 1
echo "$VERSION" > library/version
ls -l library

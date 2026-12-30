#!/bin/sh
# tools/steam/upload.sh ACCOUNT [--preview]: uploads what export-steam.sh has made, with Valve's steamcmd, which asks for the password
# itself. It never goes through here. With --preview, steamcmd only looks through all of it. Players get nothing of it until it's set live in Steamworks.
cd "$(dirname "$0")/../.." || exit 1
case "$1" in "" | -*) echo "Which Steam account? tools/steam/upload.sh ACCOUNT [--preview]" && exit 1 ;; esac
case "$2" in "" | --preview) ;; *) echo "Only the name: steamcmd asks for the password itself" && exit 1 ;; esac
command -v "${STEAMCMD:=steamcmd}" > /dev/null || { echo "steamcmd isn't there: see tools/steam/README.md" && exit 1; }
script=$(bun tools/steam/scripts.ts ${2:+"$2"}) || exit 1
exec "$STEAMCMD" +login "$1" +run_app_build "$script" +quit

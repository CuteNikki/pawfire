#!/bin/sh
# tools/mac/icon.sh: makes icon.png, the app's icon on a Mac, out of branding/icon.svg. Macs show an icon as it is, so it has the round
# corners and the empty edge that Apple's own ones have: 824 of 1024 pixels wide. Godot turns it into an .icns.
cd "$(dirname "$0")" || exit 1
inner=$(sed 's/<svg [^>]*>//; s/<\/svg>//' ../../../../branding/icon.svg)
echo "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\"><clipPath id=\"edge\"><rect x=\"100\" y=\"100\" width=\"824\" height=\"824\" rx=\"186\"/></clipPath><g clip-path=\"url(#edge)\"><g transform=\"translate(100 100) scale(1.609375)\">$inner</g></g></svg>" |
  rsvg-convert --width 1024 --height 1024 --output icon.png

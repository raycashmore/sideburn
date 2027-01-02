#!/bin/zsh
# Draws App/Sideburn.icns from the Elyx design. Run it after changing the icon. Needs the elyx command.
set -euo pipefail
cd "${0:A:h}/.."
design=Design/Sideburn/screens/AppIcon.elyx
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
iconset="$work/Sideburn.iconset"
mkdir "$iconset"

# Usage: draw <pixels> <file name>
draw() {
  elyx render $design --ref AppIcon --no-annotations --scale $(( $1 / 512.0 )) -o "$iconset/$2.png" >/dev/null
  # iconutil silently leaves out an image of the wrong size. A shadow past the frame causes one.
  local width=$(sips -g pixelWidth "$iconset/$2.png" | awk '/pixelWidth/ {print $2}')
  if [[ $width != $1 ]]; then
    echo "$2 came out $width pixels wide, not $1." >&2
    exit 1
  fi
}

# No 16 or 32 pixel images: macOS puts those on a grey plate, but scales this one down cleanly.
draw 64 icon_32x32@2x
draw 128 icon_128x128
draw 256 icon_128x128@2x
draw 256 icon_256x256
draw 512 icon_256x256@2x
draw 512 icon_512x512
draw 1024 icon_512x512@2x
iconutil --convert icns "$iconset" --output App/Sideburn.icns
echo "Drew App/Sideburn.icns"

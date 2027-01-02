#!/bin/zsh
# Builds Sideburn.app and Sideburn Recorder.app. Usage: scripts/build-app.sh [folder]
# The folder is build unless you give another. Signing with a development
# identity keeps the audio permission across rebuilds; ad-hoc signing asks again each time.
set -euo pipefail
cd "${0:A:h}/.."
unset SDKROOT
folder=${1:-build}

# Replacing an open app could spoil a recording in progress.
if pgrep -fq "^$PWD/$folder/Sideburn[^/]*\.app/"; then
  echo "Sideburn is open from $folder. Quit it, then build again." >&2
  exit 1
fi

swift build -c release --product SideburnRecorder
swift build -c release --product Sideburn
products=$(swift build -c release --show-bin-path)
identity=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')

# Usage: bundle <product> <app name> [resource...]
bundle() {
  local product=$1 app="$folder/$2.app"
  shift 2
  rm -rf "$app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  cp "App/$product.plist" "$app/Contents/Info.plist"
  cp "$products/$product" "$app/Contents/MacOS/$product"
  if (( $# )); then cp "$@" "$app/Contents/Resources/"; fi
  codesign --force --sign "${identity:--}" "$app"
  echo "Built $app"
}

design=Design/Sideburn/resources
glyphs=(brushed check cross folder marker next play previous record stop)
bundle SideburnRecorder "Sideburn Recorder"
bundle Sideburn Sideburn App/Sideburn.icns $design/fonts/* $design/assets/${^glyphs}.svg

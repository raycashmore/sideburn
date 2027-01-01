#!/bin/zsh
# Builds build/Sideburn.app and build/Sideburn Recorder.app. Signing with a development
# identity keeps the audio permission across rebuilds; ad-hoc signing asks again each time.
set -euo pipefail
cd "${0:A:h}/.."
unset SDKROOT

swift build -c release --product SideburnRecorder
swift build -c release --product Sideburn
products=$(swift build -c release --show-bin-path)
identity=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')

# Usage: bundle <product> <app name> [resource...]
bundle() {
  local product=$1 app="build/$2.app"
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
bundle Sideburn Sideburn $design/fonts/* $design/assets/${^glyphs}.svg

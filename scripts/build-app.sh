#!/bin/zsh
# Builds build/Sideburn Recorder.app. Signing with a development identity keeps the
# audio permission across rebuilds; ad-hoc signing asks again each time.
set -euo pipefail
cd "${0:A:h}/.."
unset SDKROOT

swift build -c release --product SideburnRecorder
app="build/Sideburn Recorder.app"
mkdir -p "$app/Contents/MacOS"
cp App/Info.plist "$app/Contents/Info.plist"
cp .build/release/SideburnRecorder "$app/Contents/MacOS/SideburnRecorder"

identity=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
codesign --force --sign "${identity:--}" "$app"
echo "Built $app"

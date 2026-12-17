#!/bin/zsh
# Builds build/Mixtape Recorder.app. Signing with a development identity keeps the
# audio permission across rebuilds; ad-hoc signing asks again each time.
set -euo pipefail
cd "${0:A:h}/.."
unset SDKROOT

swift build -c release --product MixtapeRecorder
app="build/Mixtape Recorder.app"
mkdir -p "$app/Contents/MacOS"
cp App/Info.plist "$app/Contents/Info.plist"
cp .build/release/MixtapeRecorder "$app/Contents/MacOS/MixtapeRecorder"

identity=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
codesign --force --sign "${identity:--}" "$app"
echo "Built $app"

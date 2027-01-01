#!/bin/zsh
# Draws each screen of the app to a PNG at 2x. Usage: scripts/screenshots.sh <folder>
set -euo pipefail
folder=${1:?usage: scripts/screenshots.sh <folder>}
mkdir -p "$folder"
export SIDEBURN_SCREENSHOTS="${folder:A}"
cd "${0:A:h}/.."
# Its own copy, so you can keep using the app in build.
export SIDEBURN_APP="$PWD/build/screenshots/Sideburn.app"
scripts/build-app.sh build/screenshots
swift test --filter ScreenTests
echo "Saved to $SIDEBURN_SCREENSHOTS"

#!/bin/zsh
# Draws each screen of the app to a PNG at 2x. Usage: scripts/screenshots.sh <folder>
set -euo pipefail
folder=${1:?usage: scripts/screenshots.sh <folder>}
mkdir -p "$folder"
export SIDEBURN_SCREENSHOTS="${folder:A}"
cd "${0:A:h}/.."
scripts/build-app.sh
swift test --filter ScreenTests
echo "Saved to $SIDEBURN_SCREENSHOTS"

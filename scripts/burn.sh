#!/bin/zsh
# Turns a marked recording into an audio CD. Read docs/burning-discs.md first.
#   scripts/burn.sh prepare  <recording.caf>         converts the mix into build/disc
#   scripts/burn.sh rehearse <recording.caf>         goes through a burn with the laser off
#   scripts/burn.sh burn     <recording.caf>         uses up a blank CD-R
#   scripts/burn.sh check    <recording.caf> <disc>  compares the disc in /Volumes with the mix
set -euo pipefail
cd "${0:A:h}/.."
unset SDKROOT
swift build -c release --product SideburnBurner >&2
exec caffeinate -i "$(swift build -c release --show-bin-path)/SideburnBurner" "$@"

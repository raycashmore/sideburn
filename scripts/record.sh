#!/bin/zsh
# Records whatever the Mac plays. Usage: scripts/record.sh [seconds]
# Without a duration, press Control-C to stop.
set -euo pipefail
cd "${0:A:h}/.."
app="$PWD/build/Mixtape Recorder.app"
[[ -d "$app" ]] || scripts/build-app.sh

mkdir -p recordings
output="$PWD/recordings/$(date +%Y-%m-%d-%H%M%S).caf"
log="${output:r}.log"
: > "$log"

# Opened as an app so macOS asks for permission for Mixtape, not the terminal.
open -n -W --stdout "$log" --stderr "$log" "$app" --args "$output" "$@" &
opener=$!
tail -f "$log" &
tailer=$!
trap 'kill $tailer 2>/dev/null || true' EXIT
trap 'pid=$(awk "/^STARTING: pid/ {print \$3 + 0}" "$log"); [[ -n "$pid" ]] && kill -TERM $pid' INT TERM

while kill -0 $opener 2>/dev/null; do wait $opener || true; done
sleep 0.3
grep -q '^SAVED' "$log" || exit 1
! grep -q '^FAILED' "$log"
echo "$output"

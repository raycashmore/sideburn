# Sideburn

Records whatever this Mac is playing, from any app, into one lossless file. You
keep hearing the music while it records, and the microphone stays off.

This is the capture proof for the first milestone, a two-track CD. Marking
tracks and burning come next.

## Record

Needs macOS 15 or later and Xcode.

```sh
scripts/build-app.sh      # after changing code
scripts/record.sh         # Control-C stops
scripts/record.sh 30      # stops after 30 seconds
```

The first run asks for permission to record system audio. Recordings and their
logs land in `recordings/`, which Git ignores. Files are 48 kHz stereo, 32-bit
float, at about 23 MB a minute.

macOS does not say when permission is denied or an app blocks recording: it
delivers silence. The recorder warns after five seconds of silence while an app
has audio open. A paused browser tab can also trigger that warning.

Everything the Mac plays is recorded, including notification sounds.

## Test

```sh
swift test
```

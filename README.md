# Sideburn

A Mac app for making a mix CD together. Press Record, take turns choosing songs,
then burn the result to an audio CD.

![Design for the recording screen: a brushed metal deck with a green LCD](docs/recording.png)

*This is the design. The app doesn't look like this yet.*

## What works today

| Step | Status |
|---|---|
| Record what the Mac is playing | Works, from the command line |
| Mark where tracks start | Designed |
| Name the songs | Designed |
| Burn an audio CD | Designed |

Sideburn records sound from any app into one lossless file. You keep hearing the
music while it records, and the microphone stays off. Recordings stay on your Mac.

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

## Record only what you're allowed to copy

Use Sideburn for audio you made or have the right to copy. The rules on personal
copies differ between countries, and many services set their own terms. Sideburn
does not get around copy protection. If an app blocks recording, you get silence.

## Design

The screens are [Elyx](https://elyx.design) files in `Design/Sideburn`. Start with
`screens/MetalDeck.elyx`. The other screens are earlier studies, from when the
app was called Mixtape. The songs and artists shown are made up.

| Marking tracks | Burning |
|---|---|
| ![Design for marking where a track starts](docs/marking.png) | ![Design for burning the disc](docs/burning.png) |

## Test

```sh
swift test
```

## Licence

The code and designs use the [MIT licence](LICENSE). The two display fonts in
`Design/Sideburn/resources/fonts`, DSEG and Doto, keep their own SIL Open Font
License, included beside them.

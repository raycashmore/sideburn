# Sideburn

A Mac app for making a mix CD together. Press Record, take turns choosing songs,
then burn the result to an audio CD.

![Marking where the third track starts, on a brushed metal deck with a green LCD](docs/app-marking.png)

## What works today

| Step | Status |
|---|---|
| Record what the Mac is playing | Works, in the app |
| Mark where tracks start | Works, in the app |
| Name the songs | Works, in the app |
| Burn an audio CD | In testing, from the command line |

Sideburn records sound from any app into one lossless file. You keep hearing the
music while it records, and the microphone stays off. Recordings stay on your Mac.

## Record

Needs macOS 15 or later and Xcode.

```sh
scripts/build-app.sh      # after changing code
open build/Sideburn.app
```

Press Record, then play music in any app. Press Add Marker as each new song starts.
Press Stop to go straight on to marking.

![Recording the sixth track, with 57 minutes left on the disc](docs/app-recording.png)

The first time, macOS asks for permission to record system audio. Nothing else plays in
Sideburn while it records. If Sideburn quits or crashes part-way, what it recorded is kept.

NO SOUND appears after five seconds of silence. macOS does not say when permission is
denied or an app blocks recording: it delivers silence. A paused browser tab can look the
same as an app that blocks recording.

Recordings land in `recordings/`, which Git ignores. Files are 48 kHz stereo, 32-bit
float, at about 23 MB a minute. Everything the Mac plays is recorded, including
notification sounds.

To record from the command line instead:

```sh
scripts/record.sh         # Control-C stops
scripts/record.sh 30      # stops after 30 seconds
```

## Mark and name

Stop recording, or open an earlier recording, and press Play. Click anywhere in the top strip to go there, or click
a track's label to go to its start. Press Add Marker as each new song starts, even while
the mix plays.

The lower strip is a close-up. Drag a marker there to move it precisely. To check a
join, click just before the marker and press Play.

The dark marker starts the track you are in. That is the one Remove Marker takes away.

Click NAME on the display to name the songs, and MARK to go back. Click REC to start
a new recording or open another. The one you were working on is saved, and MARK goes back to it.

| Key | On the marking screen |
|---|---|
| Space | Play or stop |
| ← → | Previous or next track |
| Delete | Remove the dark marker, after asking |
| ⌘Z | Undo |

Markers and names are saved as you go, in a small `.sideburn` file beside the
recording. The recording itself never changes.

## Record only what you're allowed to copy

Use Sideburn for audio you made or have the right to copy. The rules on personal
copies differ between countries, and many services set their own terms. Sideburn
does not get around copy protection. If an app blocks recording, you get silence.

## Design

The screens are [Elyx](https://elyx.design) files in `Design/Sideburn`. Start with
`screens/MetalDeck.elyx`. The other screens are earlier studies, from when the
app was called Mixtape. The songs and artists shown are made up.

Burning is designed but not built yet:

![Design for burning the disc](docs/burning.png)

## Test

```sh
swift test
```

## Licence

The code and designs use the [MIT licence](LICENSE). The two display fonts in
`Design/Sideburn/resources/fonts`, DSEG and Doto, keep their own SIL Open Font
License, included beside them.

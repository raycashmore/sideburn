# Working with the disc drive

What we learned rehearsing on an LG GP60NB50. A mistake here can use up a disc.

## Before a burn

- `drutil info` lists `Test` under CD-Write. Without it, macOS turns a rehearsal
  into a real burn and gives no warning.
- `drutil status` shows a blank CD-R.
- Ray has said yes to this disc, for anything but a rehearsal.

## Run it

`scripts/burn.sh` prepares the mix, rehearses, burns and checks. Rehearse a marked
recording with the laser off:

```sh
scripts/burn.sh rehearse recordings/<name>.caf > build/burn.log 2>&1 < /dev/null
```

Send the output to a file and read it afterwards. A `drutil` burn piped through `tr`
stopped partway when `tr` failed on the progress display, and still reported exit code 0.
Run it in the background.

A rehearsal shows that the drive accepts the layout. It can't show what ends up on the
disc, and macOS can change a setting without an error. Before telling Ray that a change to
gaps, lengths or names works, get evidence from macOS or a finished disc. Reading back the
setting you just made isn't evidence.

## Gaps between songs

Asking macOS to insist on no gap (`DRPreGapIsRequiredKey`) fails on this drive with
"doesn't support the requested pregap length". Without it, macOS writes the gap asked for
on this drive. To measure another one, add silent tracks from a `DRTrack` producer to a
rehearsal, ask for gaps of 0, 75 and 150 sectors, and count what
`producePreGapForTrack` is asked to supply.

## Track lengths

macOS rounds about one track length in twenty up by a sector, and burns that much extra
silence. It ignores a corrected `DRTrackLengthKey`, so `DiscLayout` moves a marker back, or
lengthens the last track, to avoid those lengths. The disc burned on 1 January 2027 came
before this fix, so `check` reports its track 3 as the wrong length.

## After a burn

1. Look for `Burn finished` in `~/Library/Logs/DiscRecording.log`. `Burn started`
   alone means it was cut short.
2. The drive lets go of the disc when a burn or rehearsal ends or fails, whatever the
   completion or failure action says. Ask Ray to put the same disc back in. Every attempt
   costs Ray a trip to the drive, so settle what you can without the disc first.
3. Read it with `drutil status` and `drutil trackinfo`. A rehearsal has passed only
   when it finished and the disc then reads as blank.

While waiting for a disc, poll `drutil status` in the background so work carries on as
soon as it is in.

Once a real burn is mounted, compare it with the prepared mix:

```sh
scripts/burn.sh check recordings/<name>.caf "/Volumes/Audio CD"
```

After changing how `check` reads a disc, try it on a mounted CD before the next burn. The
tests only imitate one.

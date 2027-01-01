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

## Gaps between songs

Asking macOS to insist on no gap (`DRPreGapIsRequiredKey`) fails on this drive with
"doesn't support the requested pregap length". Without it, macOS could in theory pick
another gap. It doesn't here: in a full rehearsal, silent test tracks that asked for gaps
of 0, 75 and 150 sectors were asked to supply exactly that many. Measure again for
another drive.

## Track lengths

macOS rounds about one track length in twenty up by a sector, and burns that much extra
silence. It ignores a corrected length, so `DiscLayout` moves a marker back, or
lengthens the last track, to avoid those lengths. The first disc, burned on 1 January 2027 before this fix, has 13 ms of
extra silence at the end of track 3. Every other sample matched the mix, but
`check` now reports that disc's track 3 as the wrong length.

## After a burn

1. Look for `Burn finished` in `~/Library/Logs/DiscRecording.log`. `Burn started`
   alone means it was cut short.
2. The drive lets go of the disc when a burn ends, even with `-mount`. Ask Ray to put
   the same disc back in.
3. Read it with `drutil status` and `drutil trackinfo`. A rehearsal has passed only
   when it finished and the disc then reads as blank.

While waiting for a disc, poll `drutil status` in the background so work carries on as
soon as it is in.

Once a real burn is mounted, compare it with the prepared mix:

```sh
scripts/burn.sh check recordings/<name>.caf "/Volumes/Audio CD"
```

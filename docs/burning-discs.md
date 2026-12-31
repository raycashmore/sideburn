# Working with the disc drive

What we learned rehearsing on an LG GP60NB50. A mistake here can use up a disc.

## Before a burn

- `drutil info` lists `Test` under CD-Write. Without it, macOS turns a rehearsal
  into a real burn and gives no warning.
- `drutil status` shows a blank CD-R.
- Ray has said yes to this disc, for anything but a rehearsal.

## Run it

Rehearse with the laser off, on a folder of AIFFs:

```sh
drutil burn -test -audio -noverify <folder> > build/burn.log 2>&1 < /dev/null
```

Send the output to a file and read it afterwards. A burn piped through `tr` stopped
partway when `tr` failed on the progress display, and still reported exit code 0.
Run it in the background: two 10-second tracks take about 35 seconds at 24x.

## After a burn

1. Look for `Burn finished` in `~/Library/Logs/DiscRecording.log`. `Burn started`
   alone means it was cut short.
2. The drive lets go of the disc when a burn ends, even with `-mount`. Ask Ray to put
   the same disc back in.
3. Read it with `drutil status` and `drutil trackinfo`. A rehearsal has passed only
   when it finished and the disc then reads as blank.

While waiting for a disc, poll `drutil status` in the background so work carries on as
soon as it is in.

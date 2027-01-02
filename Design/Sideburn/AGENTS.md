# Sideburn design

`screens/MetalDeck.elyx` is the agreed design. Build from it and edit it directly.
Its display and keys live in `blocks/DeckParts.elyx`, so change those there and
every screen follows. `screens/TwoTrackWalkthrough.elyx` shows the same screens
with two songs, as instances that override only what differs. The other screens are studies kept as history, including the
ones that still say Mixtape.

`screens/AppIcon.elyx` is the agreed app icon. After changing it, run `scripts/make-icon.sh`.
The other `AppIcon…` screens are studies.

## The deck

- The LCD leads every step. The display and keys keep their places; a panel opens
  below when a step needs room.
- Think of a real deck: few keys, each with one job. Each step has its own keys, and within
  a step they never move, appear or change their words. A key that can't be used dims,
  but Play, Stop, Previous and Next on MARK and NAME only dim behind a sheet.
  - REC: Record, Stop, Add Marker, Open
  - MARK: Play, Stop, Previous, Next, Add Marker, Remove Marker
  - NAME: Play, Stop, Previous, Next
  - BURN: Burn CD, Stop
- The first key starts things and the second is always Stop. Every key is a sixth of the deck
  wide. Fewer keys leave bare metal; never stretch one to fill the space.
  Don't add a key for something the existing keys and the waveform already do.
- Ray chose this over one row shared by every step, because burning had no place in it.
- Every key is brushed metal. The starting key stays pushed in with its light on until it is
  done: green for Play, red for Record and Burn CD. Stop has no state of its own.
- The BURN keys on the finished, failed and stop-burning screens are older. Fit them to the
  rules above when burning is built, and the suggestion keys on NAME when suggestions are.
- Selection, markers and waveforms use the LCD's dark green. Red means recording,
  burning, removing or a problem.
- The step words on the LCD are tabs: REC, MARK, NAME, BURN. Click one to go to that
  step. While recording, the other tabs are off.
- REC is always a blank deck that says NEW RECORDING, so it is clear what Record starts.
  MARK and NAME go back to the open mix, which stays until another is recorded or opened.
- States like NO SOUND go in the message line, never in the row of tabs. It says STARTING
  until macOS lets Sideburn record.
- Marking has one playhead. Play starts from it and Stop leaves it there. TIME counts
  from the start of the track, as on a CD player. Remove Marker, or the Delete key, takes
  away the start of the track the playhead is in. In the close-up that marker is dark
  and the others are pale outlines.
- The disc appears from Ready to burn onwards.
- No captions that reassure, coach or explain. The display shows state and facts;
  the keys say what happens next. Fix an unclear screen instead of captioning it.
- `DeckConfirm` asks before burning a disc, stopping a burn and removing a marker.
  Nothing else gets a popup. It names what it acts on and leaves it in sight.
- `DeckConfirm` is a Mac OS X 10.2 sheet: pinstripes, disc icon on the left, gel buttons
  at the bottom right. Apple coloured the default button blue. Ours is red when it
  removes something or burns.
- The period is Mac OS X 10.2. Before drawing a control that is not on the deck yet,
  find it in Apple's 2002 Aqua Human Interface Guidelines and use its measurements:
  https://daringfireball.net/misc/2026/07/2002%20Aqua%20Human%20Interface%20Guidelines.pdf
  Sheets are on pages 72, 97 and 155, and push buttons on pages 120 to 122.
- The app draws the deck at 60% of the size here, 504 points wide. Its text, icons
  and unlit step words are larger and stronger than these screens to stay readable.
  The sizes in `Sources/Sideburn` are the agreed ones.
- Before building a new screen, popup or key, show Ray the design at the size the app will
  draw it. Draw every tab it affects, and each way you can arrive: with nothing open, and
  with a mix open.
- Songs and artists are made up.

## Elyx gotchas

- The app and `elyx render` can lay out the same file differently. A stack holding
  an `ignore-stack` child rendered correctly in the CLI but overlapped in the app.
  Give each part of a control its own fixed row, and ask Ray to check in the app.
- A project font needs a `use "resources/fonts/…"` line in each file that uses it.
- `icon` fails to parse as a layer name. The parts use `glyph`.
- `elyx diagnostics` passes an invalid value, such as `display: .flex`, and
  `elyx normalize` deletes it. Look values up with `elyx man`, then render the screen.

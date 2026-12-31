# Sideburn design

`screens/MetalDeck.elyx` is the agreed design. Build from it and edit it directly.
Its display and keys live in `blocks/DeckParts.elyx`, so change those there and
every screen follows. `screens/TwoTrackWalkthrough.elyx` shows the same screens
with two songs, as instances that override only what differs. The other screens are studies kept as history, including the
ones that still say Mixtape.

## The deck

- The LCD leads every step. The display and keys keep their places; a panel opens
  below when a step needs room.
- Think of a real deck: few keys, each with one job, that never move, swap or change
  their words. MARK and NAME share one row: Play, Stop, Previous, Next, Add Marker and
  Remove Marker, all the same width. The marker keys dim when they can't be used; the
  first four never do, except behind a sheet.
  Don't add a key for something the existing keys and the waveform already do.
- Every key is brushed metal. On the MARK and NAME row Play stays pushed in, with a bright
  green light, while it is playing. Stop has no state of its own. Elsewhere a light
  marks the main key: green, or red for Record.
- The NAME design still shows keys for confirming suggested songs. Fit those to the
  shared row when suggestions are built.
- Selection, markers and waveforms use the LCD's dark green. Red means recording,
  burning, removing or a problem.
- The step words on the LCD are tabs: REC, MARK, NAME, BURN. Click one to go to that
  step. REC goes back to the start to open another recording, and keeps the mix until
  one opens. States like NO SOUND go in the message line, never in that row.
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
- Before building a new screen or popup, show Ray the design at the size the app will draw it.
- Songs and artists are made up.

## Elyx gotchas

- The app and `elyx render` can lay out the same file differently. A stack holding
  an `ignore-stack` child rendered correctly in the CLI but overlapped in the app.
  Give each part of a control its own fixed row, and ask Ray to check in the app.
- A project font needs a `use "resources/fonts/…"` line in each file that uses it.
- `icon` fails to parse as a layer name. The parts use `glyph`.
- `elyx diagnostics` passes an invalid value, such as `display: .flex`, and
  `elyx normalize` deletes it. Look values up with `elyx man`, then render the screen.

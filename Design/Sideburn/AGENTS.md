# Sideburn design

`screens/MetalDeck.elyx` is the agreed design. Build from it and edit it directly.
Its display and keys live in `blocks/DeckParts.elyx`, so change those there and
every screen follows. `screens/TwoTrackWalkthrough.elyx` shows the same screens
with two songs, as instances that override only what differs. The other screens are studies kept as history, including the
ones that still say Mixtape.

## The deck

- The LCD leads every step. The display and keys keep their places; a panel opens
  below when a step needs room.
- Every key is brushed metal. A small light marks the main one: green, or red for
  Record.
- Selection, markers and waveforms use the LCD's dark green. Red means recording,
  burning or a problem.
- The step words on the LCD are tabs: REC, MARK, NAME, BURN. Click one to go to that
  step. States like NO SOUND go in the message line, never in that row.
- Marking has one playhead. Away from a marker the keys are Play, Add Marker and Name
  Songs. The keys that change a marker join them when the playhead is on one.
- The disc appears from Ready to burn onwards.
- No captions that reassure, coach or explain. The display shows state and facts;
  the keys say what happens next. Fix an unclear screen instead of captioning it.
- A step that can't be undone asks first with `DeckConfirm`: burning a disc, and
  stopping a burn. Nothing else gets a popup.
- The app draws the deck at 60% of the size here, 504 points wide. Its text, icons
  and unlit step words are larger and stronger than these screens to stay readable.
  The sizes in `Sources/Sideburn` are the agreed ones.
- Before building a new screen, show Ray the design at the size the app will draw it.
- Songs and artists are made up.

## Elyx gotchas

- The app and `elyx render` can lay out the same file differently. A stack holding
  an `ignore-stack` child rendered correctly in the CLI but overlapped in the app.
  Give each part of a control its own fixed row, and ask Ray to check in the app.
- A project font needs a `use "resources/fonts/…"` line in each file that uses it.
- `icon` fails to parse as a layer name. The parts use `glyph`.

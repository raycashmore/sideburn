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
- The disc appears from Ready to burn onwards.
- Songs and artists are made up.

## Elyx gotchas

- The app and `elyx render` can lay out the same file differently. A stack holding
  an `ignore-stack` child rendered correctly in the CLI but overlapped in the app.
  Give each part of a control its own fixed row, and ask Ray to check in the app.
- A project font needs a `use "resources/fonts/…"` line in each file that uses it.
- `icon` fails to parse as a layer name. The parts use `glyph`.

# Sideburn

Record a mix together from whatever the Mac is playing, then burn it to an audio CD.

- Use Notion → Projects → Sideburn for the spec and project decisions.
  Resume Active, Waiting or Review before taking the lowest Ready rank.
  Update the issue’s State, Next action, handoff and evidence at session end.
- Capture system output only. Never open the microphone.
- Offer playback only when recording has stopped. The tap would record it.
- Tests record with `FakeRecorder`. `Recorder` needs a permission macOS gives each app
  separately, so try real sound in `build/Sideburn.app`.
- The master recording is lossless and never edited in place.
- Recordings stay on this Mac. Never commit audio.
- Native Core Audio taps only; do not install an audio driver.
- This repo is public. Keep family details and private Notion content out of it.
- Before any command that burns or rehearses a disc, read `docs/burning-discs.md`.
- For UI work, start with `Design/Sideburn/AGENTS.md`. After a UI change, run
  `scripts/screenshots.sh <folder>` and look at the pictures. Add new screens to
  `ScreenTests`, and replace `docs/app-marking.png` or `docs/app-recording.png` when that
  screen changes.
- The pictures leave out SwiftUI's `.brightness`. Draw states with colours or overlays,
  so what you check is what Ray sees.
- Simulated mouse events reach buttons but not SwiftUI drag gestures. Test the
  `MixSession` calls a gesture makes, and ask Ray to try the drag by hand.
- CI fails on compiler warnings and formatting. Fix formatting with
  `swift format -i -r Sources Tests Package.swift`.

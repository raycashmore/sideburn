import SwiftUI

/// The first track has no marker of its own, so its keys offer to add the next one.
struct MarkKeys: View {
    let session: MixSession

    var body: some View {
        KeyRow {
            if session.selected == 0 {
                DeckKey("Add Marker", glyph: "marker", isLit: true) { session.addMarker() }
                    .disabled(session.open?.mix.canAddMarker(in: 0) != true)
            } else {
                DeckKey("Remove Marker", glyph: "cross") { session.removeSelectedMarker() }
                    .frame(width: 160)
                DeckKey("Earlier", glyph: "back") { session.nudgeMarker(bySeconds: -0.1) }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                    .buttonRepeatBehavior(.enabled)
                    .frame(width: 106)
                if session.open?.player.isPlaying == true {
                    DeckKey("Stop", glyph: "stop", isLit: true) { session.listenToJoin() }
                        .keyboardShortcut(.space, modifiers: [])
                } else {
                    DeckKey("Listen to the Join", glyph: "play", isLit: true) { session.listenToJoin() }
                        .keyboardShortcut(.space, modifiers: [])
                }
                DeckKey("Later", glyph: "forward") { session.nudgeMarker(bySeconds: 0.1) }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                    .buttonRepeatBehavior(.enabled)
                    .frame(width: 106)
            }
            DeckKey("Name Songs", glyph: "names") { session.show(.name) }
                .frame(width: 136)
        }
    }
}

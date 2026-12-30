import SwiftUI

/// The same keys in the same places for every step, as on a real deck. The light shows that it is playing.
struct TransportKeys: View {
    let session: MixSession

    /// What the Delete key sends. SwiftUI's `.delete` is a different character, and never matches it here.
    private static let deleteKey = KeyEquivalent("\u{7F}")

    var body: some View {
        let isPlaying = session.open?.player.playing != nil
        let isMarking = session.step == .mark
        // While naming, these keys have to type in the text fields.
        let space = isMarking ? KeyboardShortcut(.space, modifiers: []) : nil
        KeyRow {
            Group {
                DeckKey("Play", glyph: "play", isLit: isPlaying) { session.play() }
                    .keyboardShortcut(isPlaying ? nil : space)
                DeckKey("Stop", glyph: "stop") { session.stop() }
                    .keyboardShortcut(isPlaying ? space : nil)
                DeckKey("Previous", glyph: "previous") { session.previous() }
                    .keyboardShortcut(isMarking ? KeyboardShortcut(.leftArrow, modifiers: []) : nil)
                DeckKey("Next", glyph: "next") { session.next() }
                    .keyboardShortcut(isMarking ? KeyboardShortcut(.rightArrow, modifiers: []) : nil)
            }
            .frame(width: 118)
            DeckKey("Add Marker", glyph: "marker") { session.addMarker() }
                .disabled(!isMarking || !session.canAddMarker)
            DeckKey("Remove Marker", glyph: "cross") { session.askToRemoveMarker() }
                .keyboardShortcut(isMarking ? KeyboardShortcut(Self.deleteKey, modifiers: []) : nil)
                .disabled(!isMarking || session.selected == 0)
        }
    }
}

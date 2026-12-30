import SwiftUI

/// Listening and adding a marker always work. The other keys appear at a marker, because they change it.
struct MarkKeys: View {
    let session: MixSession

    var body: some View {
        let playing = session.open?.player.playing
        let isAtMarker = session.selectedMarker != nil
        KeyRow {
            DeckKey(playing == .mix ? "Stop" : "Play", glyph: playing == .mix ? "stop" : "play", isLit: !isAtMarker) {
                session.listenToMix()
            }
            .keyboardShortcut(isAtMarker ? nil : KeyboardShortcut(.space, modifiers: []))
            .frame(width: isAtMarker ? 72 : nil)
            DeckKey("Add Marker", glyph: "marker") { session.addMarker() }
                .disabled(!session.canAddMarker)
                .frame(width: isAtMarker ? 118 : 160)
            if isAtMarker { markerKeys(isPlaying: playing == .join) }
            DeckKey("Name Songs", glyph: "names") { session.show(.name) }
                .frame(width: isAtMarker ? 122 : 136)
        }
    }

    @ViewBuilder private func markerKeys(isPlaying: Bool) -> some View {
        DeckKey("Remove", glyph: "cross") { session.removeSelectedMarker() }
            .frame(width: 88)
        DeckKey("Earlier", glyph: "back") { session.nudgeMarker(bySeconds: -0.1) }
            .keyboardShortcut(.leftArrow, modifiers: [])
            .buttonRepeatBehavior(.enabled)
            .frame(width: 82)
        DeckKey(isPlaying ? "Stop" : "Listen to the Join", glyph: isPlaying ? "stop" : "play", isLit: true) {
            session.listenToJoin()
        }
        .keyboardShortcut(.space, modifiers: [])
        DeckKey("Later", glyph: "forward") { session.nudgeMarker(bySeconds: 0.1) }
            .keyboardShortcut(.rightArrow, modifiers: [])
            .buttonRepeatBehavior(.enabled)
            .frame(width: 72)
    }
}

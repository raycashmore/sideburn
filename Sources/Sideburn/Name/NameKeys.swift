import SwiftUI

struct NameKeys: View {
    let session: MixSession

    private var isLastTrack: Bool { session.selected + 1 == session.open?.mix.tracks.count }

    var body: some View {
        KeyRow {
            Group {
                if session.open?.player.playing == .track {
                    DeckKey("Stop", glyph: "stop") { session.listenToTrack() }
                } else {
                    DeckKey("Play", glyph: "play") { session.listenToTrack() }
                }
            }
            .frame(width: 138)
            DeckKey("Next Song", glyph: "forward", isLit: true) { session.select(session.selected + 1) }
                .disabled(isLastTrack)
            DeckKey("Edit Markers", glyph: "marker") { session.show(.mark) }
                .frame(width: 160)
        }
    }
}

import SwiftUI

/// The keys for recording. Record stays pushed in until Stop.
struct RecordKeys: View {
    let session: MixSession

    var body: some View {
        let live = session.live
        let isBusy = session.isReading
        KeyRow {
            DeckKey("Record", glyph: "record", isDown: live != nil, isRed: true) { session.record() }
                .disabled(isBusy)
            DeckKey("Stop", glyph: "stop") { session.stopRecording() }
                .disabled(isBusy || live?.isRunning != true)
            DeckKey("Add Marker", glyph: "marker") { live?.addMarker() }
                .disabled(isBusy || live?.mix.canStartTrack != true)
            DeckKey("Open", glyph: "folder") { session.chooseRecording() }
                .disabled(isBusy || live != nil)
        }
    }
}

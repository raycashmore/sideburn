import SwiftUI

/// The whole mix on top, for choosing a track or moving a marker a long way.
/// Below it, a close-up of the join.
struct MarkPanel: View {
    let session: MixSession
    let open: MixSession.OpenMix
    let selected: Int

    var body: some View {
        ZStack(alignment: .topLeading) {
            OverviewStrip(session: session, open: open, selected: selected).at(20, 16)
            // A new close-up for each track, so a drag can't carry over to another marker.
            JoinView(session: session, open: open, index: selected).id(selected).at(20, 104)
        }
    }
}

/// The pale green card behind a waveform.
struct WaveCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.lcdPaper)
            .clipShape(.rect(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color(red: 0.357, green: 0.384, blue: 0.341)))
    }
}

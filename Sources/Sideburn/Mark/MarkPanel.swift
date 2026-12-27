import SwiftUI

/// The whole mix on top, for choosing a track or moving a marker a long way.
/// Below it, a close-up of the join.
struct MarkPanel: View {
    let session: MixSession
    let open: MixSession.OpenMix

    var body: some View {
        ZStack(alignment: .topLeading) {
            OverviewStrip(session: session, open: open).at(20, 16)
            JoinView(session: session, open: open).at(20, 104)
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

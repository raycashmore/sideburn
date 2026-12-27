import AppKit
import SwiftUI

/// The brushed metal window. The display and keys keep their places; a panel opens below for a mix.
struct DeckView: View {
    let session: MixSession
    @Environment(\.undoManager) private var undoManager

    /// Asked of AppKit, not measured from this view: its height depends on the answer.
    private static let titleBarHeight = NSWindow.frameRect(forContentRect: .zero, styleMask: .titled).height

    private var height: CGFloat { session.open == nil ? 344 : 596 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            metal
            Text(session.open?.name ?? "Sideburn")
                .font(Theme.label(13, bold: true))
                .frame(width: 840)
                .at(0, 7)
            DeckDisplay(session: session).at(24, 40)
            keys.at(24, 256)
            if let open = session.open {
                panel(for: open).at(24, 336)
            }
        }
        .foregroundStyle(Theme.text)
        .frame(width: 840, height: height, alignment: .topLeading)
        .clipped()
        // The window adds its title bar to this height, and the deck draws up behind it.
        .frame(height: height - Self.titleBarHeight, alignment: .bottom)
        .preferredColorScheme(.light)
        .onOpenURL { session.openRecording(at: $0) }
        .onChange(of: undoManager, initial: true) { session.undoManager = undoManager }
    }

    private var metal: some View {
        LinearGradient(
            stops: [
                .init(color: Color(white: 0.761), location: 0),
                .init(color: Color(white: 0.871), location: 0.25),
                .init(color: Color(white: 0.737), location: 0.5),
                .init(color: Color(white: 0.827), location: 0.75),
                .init(color: Color(white: 0.725), location: 1),
            ],
            startPoint: UnitPoint(x: 0, y: 0.4), endPoint: UnitPoint(x: 1, y: 0.6)
        )
        .overlay(alignment: .top) {
            VStack(spacing: 0) {
                Theme.artwork("brushed")
                Theme.artwork("brushed")
            }
            .fixedSize()
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var keys: some View {
        if session.open == nil {
            KeyRow {
                DeckKey("Open a Mix", glyph: "folder", isLit: true) { session.chooseRecording() }
                    .disabled(session.isReading)
            }
        } else {
            switch session.step {
            case .mark: MarkKeys(session: session)
            case .name: NameKeys(session: session)
            }
        }
    }

    private func panel(for open: MixSession.OpenMix) -> some View {
        // The selection travels with the tracks it points into, so a view never holds one without the other.
        Group {
            switch session.step {
            case .mark: MarkPanel(session: session, open: open, selected: session.selected)
            case .name: NamePanel(session: session, mix: open.mix, selected: session.selected)
            }
        }
        .frame(width: 792, height: 236, alignment: .topLeading)
        .background(Color(red: 0.957, green: 0.961, blue: 0.949).shadow(.inner(color: .black.opacity(0.19), radius: 5, y: 2)))
        .clipShape(.rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(red: 0.49, green: 0.51, blue: 0.529)))
        .shadow(color: .white.opacity(0.8), radius: 0, y: 1)
    }
}

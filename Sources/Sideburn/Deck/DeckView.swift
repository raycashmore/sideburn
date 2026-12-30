import AppKit
import SwiftUI

/// The brushed metal window. The display and keys keep their places; a panel opens below for a mix.
struct DeckView: View {
    let session: MixSession
    @Environment(\.undoManager) private var undoManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The deck is laid out near the size of the Elyx design, then drawn smaller.
    /// Text and icons are larger than in the design so they stay readable.
    private static let scale: CGFloat = 0.6

    /// Asked of AppKit, not measured from this view: its height depends on the answer.
    private static let titleBarHeight = NSWindow.frameRect(forContentRect: .zero, styleMask: .titled).height

    private var height: CGFloat { session.step == .record ? 362 : 614 }

    var body: some View {
        deck
            .disabled(session.markerToRemove != nil)
            .accessibilityHidden(session.markerToRemove != nil)
            .foregroundStyle(Theme.text)
            .frame(width: 840, height: height, alignment: .topLeading)
            .clipped()
            .scaleEffect(Self.scale, anchor: .topLeading)
            .frame(width: 840 * Self.scale, height: height * Self.scale, alignment: .topLeading)
            .overlay(alignment: .bottom) { sheet }
            // The window adds its title bar to this height, and the deck draws up behind it.
            .frame(height: height * Self.scale - Self.titleBarHeight, alignment: .bottom)
            .preferredColorScheme(.light)
            .onOpenURL { session.openRecording(at: $0) }
            .onChange(of: undoManager, initial: true) { session.undoManager = undoManager }
    }

    /// Slides out from under the title bar, which hides it on the way.
    private var sheet: some View {
        ZStack(alignment: .top) {
            Color.clear.allowsHitTesting(false)
            if let marker = session.markerToRemove {
                DeckConfirm(
                    question: "Remove the marker for track \(marker + 1)?",
                    consequence: "Track \(marker + 1) will become part of track \(marker).",
                    action: "Remove Marker",
                    proceed: { session.confirmRemoval() }, cancel: { session.cancelRemoval() }
                )
                .transition(reduceMotion ? .opacity : .move(edge: .top))
            }
        }
        .frame(height: height * Self.scale - Self.titleBarHeight)
        .clipped()
        .animation(.easeOut(duration: 0.2), value: session.markerToRemove)
    }

    private var deck: some View {
        ZStack(alignment: .topLeading) {
            metal
            Text(session.open?.name ?? "Sideburn")
                .font(Theme.label(20, bold: true))
                .lineLimit(1)
                .frame(width: 600, height: Self.titleBarHeight / Self.scale)
                .at(120, 0)
            DeckDisplay(session: session).at(24, 46)
            keys.at(24, 262)
            if let open = session.open, session.step != .record {
                panel(for: open).at(24, 354)
            }
        }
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
        if session.step == .record {
            KeyRow {
                DeckKey("Open a Recording", glyph: "folder", isLit: true) { session.chooseRecording() }
                    .disabled(session.isReading)
            }
        } else {
            TransportKeys(session: session)
        }
    }

    private func panel(for open: MixSession.OpenMix) -> some View {
        // The selection travels with the tracks it points into, so a view never holds one without the other.
        Group {
            switch session.step {
            case .record: EmptyView()
            case .mark: MarkPanel(session: session, open: open)
            case .name: NamePanel(session: session, mix: open.mix, selected: session.selected)
            }
        }
        .frame(width: 792, height: 236, alignment: .topLeading)
        .background(
            Color(red: 0.957, green: 0.961, blue: 0.949).shadow(.inner(color: .black.opacity(0.19), radius: 5, y: 2))
        )
        .clipShape(.rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(red: 0.49, green: 0.51, blue: 0.529)))
        .shadow(color: .white.opacity(0.8), radius: 0, y: 1)
    }
}

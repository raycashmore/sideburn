import SwiftUI

/// Asks before a step. It sits above the panel, so what it asks about stays in sight.
/// Return presses the lit key, and Escape cancels.
struct DeckConfirm: View {
    let question: String
    let consequence: String
    let action: String
    let proceed: () -> Void
    let cancel: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(0.35).contentShape(.rect).accessibilityHidden(true)
            VStack(spacing: 0) {
                Text(question).font(Theme.label(21, bold: true)).padding(.top, 22)
                Text(consequence).font(Theme.label(17)).padding(.top, 8)
                Spacer(minLength: 0)
                KeyRow(width: 412) {
                    DeckKey("Cancel", action: cancel).keyboardShortcut(.cancelAction)
                    DeckKey(action, isLit: true, action: proceed).keyboardShortcut(.defaultAction)
                }
                .padding(.bottom, 24)
            }
            .lineLimit(1)
            .frame(width: 460, height: 196)
            .background(Color(red: 0.925, green: 0.929, blue: 0.933), in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(red: 0.4, green: 0.412, blue: 0.424)))
            .shadow(color: .black.opacity(0.45), radius: 14, y: 10)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .at(190, 140)
        }
    }
}

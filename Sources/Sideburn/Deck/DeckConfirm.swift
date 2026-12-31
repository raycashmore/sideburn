import SwiftUI

/// Asks before a step, on a sheet as in Mac OS X 10.2. It hangs from the title bar, clear of the panel,
/// so what it asks about stays in sight. Return presses the red button, and Escape cancels.
///
/// Sizes are in screen points, from figure 8-5 of Apple's 2002 Aqua Human Interface Guidelines.
struct DeckConfirm: View {
    let question: String
    let consequence: String
    let action: String
    let proceed: () -> Void
    let cancel: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            DiscIcon().frame(width: 64, height: 64).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(question).font(Theme.label(13, bold: true))
                Text(consequence).font(Theme.label(11)).padding(.top, 8)
                HStack(spacing: 12) {
                    Spacer(minLength: 0)
                    Button("Cancel", action: cancel)
                        .buttonStyle(GelButtonStyle(gel: .clear))
                        .keyboardShortcut(.cancelAction)
                    Button(action, action: proceed)
                        .buttonStyle(GelButtonStyle(gel: .red))
                        .keyboardShortcut(.defaultAction)
                }
                .padding(.top, 18)
            }
        }
        .foregroundStyle(.black)
        .padding(EdgeInsets(top: 15, leading: 24, bottom: 20, trailing: 24))
        .frame(width: 384)
        .background { Pinstripes().opacity(0.94).shadow(color: .black.opacity(0.5), radius: 8, y: 5) }
        .overlay { Rectangle().strokeBorder(.black.opacity(0.25), lineWidth: 0.5) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

private struct Pinstripes: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            for y in stride(from: 0, to: size.height, by: 4) {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 2)), with: .color(Color(white: 0.93)))
            }
        }
    }
}

import SwiftUI

/// A brushed metal key, with a light that can be on.
struct DeckKey: View {
    private let title: String
    private let glyph: String
    private let isLit: Bool
    private let action: () -> Void

    init(_ title: String, glyph: String, isLit: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.glyph = glyph
        self.isLit = isLit
        self.action = action
    }

    var body: some View {
        Button(title, action: action)
            .buttonStyle(DeckKeyStyle(glyph: glyph, isLit: isLit))
    }
}

private struct DeckKeyStyle: ButtonStyle {
    let glyph: String
    let isLit: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 4)
                .fill(metal)
                .overlay(alignment: .top) {
                    Rectangle().fill(.white.opacity(configuration.isPressed ? 0 : 0.88)).frame(height: 1)
                }
                .overlay(alignment: .bottom) { Rectangle().fill(.black.opacity(0.22)).frame(height: 1) }
                .clipShape(.rect(cornerRadius: 4))
                .brightness(configuration.isPressed ? -0.08 : 0)
                .shadow(color: .black.opacity(0.44), radius: 1, y: 1)
            if isLit && isEnabled {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Theme.light)
                    .frame(width: 36, height: 5)
                    .shadow(color: Theme.light.opacity(0.7), radius: 3.5)
                    .offset(y: 6)
            }
            Group {
                Theme.artwork(glyph)
                    .renderingMode(.template)
                    .resizable()
                    .frame(width: 26, height: 26)
                    .offset(y: 15)
                    .accessibilityHidden(true)
                configuration.label
                    // The largest that fits “Remove Marker” on a sixth of the row.
                    .font(Theme.label(15.5, bold: true))
                    .tracking(-0.4)
                    .lineLimit(1)
                    .shadow(color: .white.opacity(0.69), radius: 0, y: 1)
                    .offset(y: 44)
            }
            .opacity(isEnabled ? 1 : 0.5)
        }
        .foregroundStyle(Theme.text)
        .frame(height: 72)
        .contentShape(.rect)
    }

    private var metal: LinearGradient {
        LinearGradient(
            colors: [0.897, 0.8, 0.695, 0.742].map { Color(white: $0) }, startPoint: .top, endPoint: .bottom)
    }
}

/// The dark well the keys sit in.
struct KeyRow<Keys: View>: View {
    @ViewBuilder let keys: Keys

    var body: some View {
        HStack(spacing: 2) { keys }
            .padding(2)
            .frame(width: 792, height: 76)
            .background(
                LinearGradient(
                    colors: [Color(white: 0.306), Color(white: 0.455), Color(white: 0.6)],
                    startPoint: .top, endPoint: .bottom),
                in: .rect(cornerRadius: 6)
            )
            .shadow(color: .white.opacity(0.8), radius: 0, y: 1)
    }
}

import SwiftUI

/// A brushed metal key, with a light that can be on. It can also stay pushed in, with a brighter light.
struct DeckKey: View {
    private let title: String
    private let glyph: String
    private let isLit: Bool
    private let isDown: Bool
    private let action: () -> Void

    init(_ title: String, glyph: String, isLit: Bool = false, isDown: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.glyph = glyph
        self.isLit = isLit
        self.isDown = isDown
        self.action = action
    }

    var body: some View {
        Button(title, action: action)
            .buttonStyle(DeckKeyStyle(glyph: glyph, isLit: isLit, isDown: isDown))
            .accessibilityAddTraits(isDown ? .isSelected : [])
    }
}

private struct DeckKeyStyle: ButtonStyle {
    let glyph: String
    let isLit: Bool
    let isDown: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let isIn = configuration.isPressed || isDown
        return ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 4)
                .fill(metal(isIn: isIn).shadow(.inner(color: .black.opacity(isIn ? 0.6 : 0), radius: 4, y: 3)))
                .overlay(alignment: .top) {
                    Rectangle().fill(.white.opacity(isIn ? 0 : 0.88)).frame(height: 1)
                }
                .overlay(alignment: .bottom) { Rectangle().fill(.black.opacity(0.22)).frame(height: 1) }
                .clipShape(.rect(cornerRadius: 4))
                .shadow(color: .black.opacity(isIn ? 0 : 0.44), radius: 1, y: 1)
            if (isLit || isDown) && isEnabled {
                RoundedRectangle(cornerRadius: 2)
                    .fill(isDown ? Theme.brightLight : Theme.light)
                    .frame(width: 36, height: 5)
                    .shadow(color: Theme.light.opacity(isDown ? 1 : 0.7), radius: isDown ? 6 : 3.5)
                    .offset(y: isIn ? 8 : 6)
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
                    .shadow(color: .white.opacity(isIn ? 0.35 : 0.69), radius: 0, y: 1)
                    .offset(y: 44)
            }
            .offset(y: isIn ? 2 : 0)
            .opacity(isEnabled ? 1 : 0.5)
        }
        .foregroundStyle(Theme.text)
        .frame(height: 72)
        .contentShape(.rect)
    }

    private func metal(isIn: Bool) -> LinearGradient {
        let shades = isIn ? [0.75, 0.66, 0.55, 0.6] : [0.897, 0.8, 0.695, 0.742]
        return LinearGradient(
            colors: shades.map { Color(white: $0) }, startPoint: .top, endPoint: .bottom)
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

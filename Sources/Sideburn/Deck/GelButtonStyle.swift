import SwiftUI

/// An Aqua push button: 20 points high, with 14-point end caps. The coloured one pulses, unless Reduce Motion is on.
struct GelButtonStyle: ButtonStyle {
    enum Gel { case clear, red }

    let gel: Gel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.label(13))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(minWidth: 69)
            .frame(height: 20)
            .background {
                if gel == .red && !reduceMotion {
                    capsule.phaseAnimator([0.0, 0.3]) { capsule, glow in
                        capsule.overlay { Capsule().fill(.white.opacity(glow)) }
                    } animation: { _ in
                        .easeInOut(duration: 0.7)
                    }
                } else {
                    capsule
                }
            }
            .overlay { Capsule().fill(.black.opacity(configuration.isPressed ? 0.2 : 0)) }
            .contentShape(.capsule)
    }

    private var capsule: some View {
        Capsule()
            .fill(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .top) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.9), .white.opacity(0.15)], startPoint: .top, endPoint: .bottom)
                    )
                    .frame(height: 8)
                    .padding(.horizontal, 5)
                    .padding(.top, 1)
            }
            .overlay { Capsule().strokeBorder(edge, lineWidth: 1) }
            .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
    }

    private var stops: [Gradient.Stop] {
        switch gel {
        case .clear:
            [
                .init(color: Color(white: 0.93), location: 0), .init(color: Color(white: 0.86), location: 0.5),
                .init(color: .white, location: 1),
            ]
        case .red:
            [
                .init(color: Color(red: 0.93, green: 0.45, blue: 0.42), location: 0),
                .init(color: Color(red: 0.91, green: 0.36, blue: 0.33), location: 0.5),
                .init(color: Color(red: 1, green: 0.74, blue: 0.69), location: 1),
            ]
        }
    }

    private var edge: LinearGradient {
        let colors =
            switch gel {
            case .clear: [Color(white: 0.4), Color(white: 0.62)]
            case .red: [Color(red: 0.45, green: 0.04, blue: 0.04), Color(red: 0.72, green: 0.25, blue: 0.22)]
            }
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }
}

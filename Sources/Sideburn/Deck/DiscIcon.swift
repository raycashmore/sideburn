import SwiftUI

/// Stands in for the app's icon until it has one.
struct DiscIcon: View {
    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size.width
            ZStack {
                Circle().fill(AngularGradient(colors: Self.sheen + Self.sheen + Self.sheen.prefix(1), center: .center))
                Circle().strokeBorder(.white.opacity(0.7), lineWidth: size * 0.02)
                Circle().strokeBorder(Color(white: 0.45), lineWidth: 0.5)
                ring(size * 0.36, fill: Color(white: 0.9).opacity(0.85))
                ring(size * 0.15, fill: Color(white: 0.98))
            }
        }
        .padding(3)
        .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
    }

    private func ring(_ diameter: CGFloat, fill: Color) -> some View {
        Circle().fill(fill).overlay { Circle().strokeBorder(Color(white: 0.55), lineWidth: 0.5) }
            .frame(width: diameter, height: diameter)
    }

    private static let sheen = [
        Color(red: 0.96, green: 0.97, blue: 0.98), Color(red: 0.72, green: 0.75, blue: 0.79),
        Color(red: 0.72, green: 0.85, blue: 0.95), Color(red: 0.75, green: 0.93, blue: 0.78),
        Color(red: 0.98, green: 0.93, blue: 0.68), Color(red: 0.97, green: 0.76, blue: 0.80),
        Color(red: 0.80, green: 0.78, blue: 0.93), Color(red: 0.70, green: 0.73, blue: 0.77),
    ]
}

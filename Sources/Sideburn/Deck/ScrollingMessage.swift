import SwiftUI

/// The big dot-matrix line. Text too long for the display scrolls, unless Reduce Motion is on.
struct ScrollingMessage: View {
    let text: String
    var size: CGFloat = 46
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var textWidth: CGFloat = 0
    @State private var shownSince = Date.now

    private let width: CGFloat = 402
    private let gap: CGFloat = 60
    private let pointsPerSecond = 60.0
    private let pause = 1.5

    private var scrolls: Bool { textWidth > width && !reduceMotion }

    var body: some View {
        TimelineView(.animation(paused: !scrolls)) { timeline in
            HStack(spacing: gap) {
                line.onGeometryChange(for: CGFloat.self, of: \.size.width) { textWidth = $0 }
                if scrolls { line.accessibilityHidden(true) }
            }
            .offset(x: scrolls ? -distance(at: timeline.date) : 0)
        }
        .frame(width: width, alignment: .leading)
        .clipped()
        .onChange(of: text) { shownSince = .now }
    }

    private var line: some View {
        Text(text).font(Theme.message(size)).foregroundStyle(Theme.ink).lineLimit(1).fixedSize()
    }

    /// Rests at the start of the text, then runs once round.
    private func distance(at date: Date) -> CGFloat {
        let lap = Double(textWidth + gap)
        let elapsed = max(0, date.timeIntervalSince(shownSince)).truncatingRemainder(
            dividingBy: pause + lap / pointsPerSecond)
        return CGFloat(max(0, elapsed - pause) * pointsPerSecond)
    }
}

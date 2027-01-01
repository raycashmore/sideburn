import SwiftUI

/// How loud each side is, in decibels below full scale.
struct LevelMeters: View {
    let left: Double
    let right: Double

    private static let segments = 40
    private static let width: CGFloat = 384
    /// Where the design puts each mark. The loud end has more room.
    private static let marks: [(decibels: Double, x: CGFloat)] = [
        (-40, 14), (-30, 80), (-20, 164), (-10, 250), (-6, 296), (-3, 332), (0, 366),
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            side("L", left).at(0, 0)
            side("R", right).at(0, 13)
            ForEach(Self.marks, id: \.decibels) { mark in
                Text("\(Int(mark.decibels))").font(Theme.label(11)).frame(width: 30).at(18 + mark.x - 15, 24)
            }
        }
        .foregroundStyle(Theme.caption)
        .frame(width: 402, height: 40, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private func side(_ name: String, _ decibels: Double) -> some View {
        HStack(spacing: 0) {
            Text(name).font(Theme.label(12, bold: true)).frame(width: 18, alignment: .leading)
            Canvas { context, size in
                let lit = Self.litSegments(at: decibels)
                let pitch = size.width / CGFloat(Self.segments)
                for segment in 0..<Self.segments {
                    let bar = CGRect(x: CGFloat(segment) * pitch, y: 0, width: pitch - 2, height: size.height)
                    context.fill(Path(bar), with: .color(segment < lit ? Theme.ink : Theme.segment.opacity(0.14)))
                }
            }
            .frame(width: Self.width, height: 9)
        }
        .frame(height: 12)
    }

    static func litSegments(at decibels: Double) -> Int {
        guard let quietest = marks.first, decibels >= quietest.decibels else { return 0 }
        // Anything over full scale lights the whole row.
        guard let next = marks.firstIndex(where: { $0.decibels > decibels }) else {
            return decibels > 0 ? segments : Int(marks[marks.count - 1].x / width * CGFloat(segments))
        }
        let (low, high) = (marks[next - 1], marks[next])
        let x = low.x + (high.x - low.x) * (decibels - low.decibels) / (high.decibels - low.decibels)
        return Int(x / width * CGFloat(segments))
    }
}

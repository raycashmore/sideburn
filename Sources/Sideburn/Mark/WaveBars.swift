import SideburnMix
import SwiftUI

/// Waveform bars, four points apart. Bars sit at fixed moments in the recording,
/// so they slide rather than flicker when the view scrolls.
struct WaveBars: View, @preconcurrency Animatable {
    let waveform: Waveform
    let secondsPerBar: Double
    var firstSecond: Double

    static let spacing: CGFloat = 4

    var animatableData: Double {
        get { firstSecond }
        set { firstSecond = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let framesPerBar = secondsPerBar * waveform.sampleRate
            let firstBar = Int((firstSecond / secondsPerBar).rounded(.down))
            let scale = waveform.loudest > 0 ? size.height / CGFloat(waveform.loudest) : 0
            var bars = Path()
            for bar in firstBar...(firstBar + Int(size.width / Self.spacing) + 1) {
                let start = Double(bar) * framesPerBar
                guard start >= 0, start < Double(waveform.length) else { continue }
                let peak = waveform.peak(from: Int64(start), to: Int64(start + framesPerBar))
                let height = max(2, CGFloat(peak) * scale)
                let x = (Double(bar) - firstSecond / secondsPerBar) * Self.spacing
                bars.addRoundedRect(
                    in: CGRect(x: x + 0.75, y: (size.height - height) / 2, width: 2.5, height: height),
                    cornerSize: CGSize(width: 1.25, height: 1.25))
            }
            context.fill(bars, with: .color(Theme.wave))
        }
        .accessibilityHidden(true)
    }
}

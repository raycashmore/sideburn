import SideburnMix
import SwiftUI

/// The tracks laid along an 80-minute disc.
struct DiscScale: View {
    let mix: Mix?
    let selected: Int
    var isRecording = false

    private let width: CGFloat = 752
    private let minutes = 80
    private let gap: CGFloat = 1.5

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 2).fill(Theme.segment.opacity(0.12)).frame(width: width, height: 20)
            if let mix {
                ForEach(mix.tracks.indices, id: \.self) { index in block(index, in: mix) }
            }
            ForEach(Array(stride(from: 0, through: minutes, by: 10)), id: \.self) { minute in
                Text("\(minute)")
                    .font(Theme.label(13))
                    .foregroundStyle(Theme.caption)
                    .frame(width: 24, alignment: minute == 0 ? .leading : minute == minutes ? .trailing : .center)
                    .at(min(max(0, x(Double(minute) * 60) - 12), width - 24), 22)
            }
        }
        .frame(width: width, height: 40, alignment: .topLeading)
        .clipped()
        .accessibilityHidden(true)
    }

    private func block(_ index: Int, in mix: Mix) -> some View {
        let blockWidth = max(2, x(mix.lengthInSeconds(of: index)) - gap)
        let isSelected = index == selected
        return RoundedRectangle(cornerRadius: 2)
            .fill(fill(isSelected: isSelected))
            .overlay {
                // A very short track has no room for its number.
                if blockWidth >= 12 {
                    Text("\(index + 1)")
                        .font(Theme.label(14, bold: true))
                        .foregroundStyle(isSelected || isRecording ? Theme.lcdPaper : Theme.ink)
                }
            }
            .frame(width: blockWidth, height: 20)
            .at(x(mix.seconds(mix.tracks[index].start)), 0)
    }

    /// While recording, what is saved is dark and the track going down is red.
    private func fill(isSelected: Bool) -> Color {
        if isRecording { return isSelected ? Theme.red : Theme.ink }
        return isSelected ? Theme.ink : Theme.segment.opacity(0.25)
    }

    private func x(_ seconds: Double) -> CGFloat { width * seconds / Double(minutes * 60) }
}

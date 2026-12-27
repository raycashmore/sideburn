import SideburnMix
import SwiftUI

struct NamePanel: View {
    let session: MixSession
    let mix: Mix

    var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(mix.tracks.indices, id: \.self) { row($0) }
                }
            }
            .frame(width: 300)
            .background(.white)
            Rectangle().fill(Color(red: 0.706, green: 0.725, blue: 0.741)).frame(width: 1)
            // New fields for each track: the cursor starts in Song, and undo never crosses songs.
            NameFields(session: session, mix: mix, index: session.selected).id(session.selected)
        }
    }

    private func row(_ index: Int) -> some View {
        let track = mix.tracks[index]
        let isSelected = index == session.selected
        return Button {
            session.select(index)
        } label: {
            HStack(spacing: 0) {
                Text("\(index + 1)")
                    .font(Theme.label(13))
                    .foregroundStyle(isSelected ? .white : Theme.quietText)
                    .frame(width: 24, alignment: .leading)
                Text(track.isNamed ? track.title : "Track \(index + 1)")
                    .font(Theme.label(14, bold: track.isNamed || isSelected))
                    .lineLimit(1)
                Spacer(minLength: 8)
                if track.isNamed && !isSelected {
                    Theme.artwork("check").renderingMode(.template).resizable()
                        .frame(width: 14, height: 14)
                        .foregroundStyle(Theme.named)
                        .accessibilityLabel("Named")
                } else {
                    Text(Theme.time(mix.lengthInSeconds(of: index)))
                        .font(Theme.label(13))
                        .foregroundStyle(isSelected ? .white : Theme.quietText)
                }
            }
            .foregroundStyle(isSelected ? .white : Theme.text)
            .padding(.horizontal, 16)
            .frame(width: 300, height: 39)
            .background(isSelected ? AnyShapeStyle(Theme.selection) : AnyShapeStyle(.clear))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

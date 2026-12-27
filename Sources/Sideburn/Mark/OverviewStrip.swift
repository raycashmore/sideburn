import SideburnMix
import SwiftUI

/// The whole recording. Click a track to select it; drag near a marker to move it.
struct OverviewStrip: View {
    let session: MixSession
    let open: MixSession.OpenMix
    let selected: Int
    @State private var drag = Drag.none

    private enum Drag: Equatable {
        case none, selecting
        case moving(Int)
    }

    private let size = CGSize(width: 752, height: 72)
    private let reach: CGFloat = 13
    private var mix: Mix { open.mix }

    var body: some View {
        ZStack(alignment: .topLeading) {
            WaveBars(
                waveform: open.waveform,
                secondsPerBar: mix.seconds(mix.length) / (size.width / WaveBars.spacing), firstSecond: 0
            )
            .frame(height: 45).at(0, 26)
            ForEach(mix.tracks.indices, id: \.self) { index in
                TrackLabel(
                    number: index + 1, length: mix.lengthInSeconds(of: index), isSelected: index == selected,
                    size: CGSize(width: x(mix.end(of: index)) - x(mix.tracks[index].start), height: size.height)
                )
                .accessibilityAction { session.select(index) }
                .at(x(mix.tracks[index].start), 0)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .modifier(WaveCard())
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if drag == .none { begin(at: value.startLocation.x) }
                    if case .moving(let index) = drag, value.translation.width != 0 {
                        session.moveMarker(of: index, to: frame(value.location.x))
                    }
                }
                .onEnded { _ in
                    drag = .none
                    withAnimation(.easeOut(duration: 0.2)) { session.endMove() }
                })
    }

    private func begin(at location: CGFloat) {
        let markers = mix.tracks.indices.dropFirst()
        let nearest = markers.min { abs(x(mix.tracks[$0].start) - location) < abs(x(mix.tracks[$1].start) - location) }
        if let nearest, abs(x(mix.tracks[nearest].start) - location) <= reach {
            drag = .moving(nearest)
            session.select(nearest)
        } else {
            drag = .selecting
            session.select(mix.tracks.lastIndex { $0.start <= frame(location) } ?? 0)
        }
    }

    private func x(_ frame: Int64) -> CGFloat { size.width * CGFloat(frame) / CGFloat(mix.length) }
    private func frame(_ x: CGFloat) -> Int64 { Int64(Double(x / size.width) * Double(mix.length)) }
}

private struct TrackLabel: View {
    let number: Int
    let length: Double
    let isSelected: Bool
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(isSelected ? Theme.segment.opacity(0.13) : .clear)
            HStack {
                Text("\(number)").font(Theme.label(16, bold: true))
                Spacer(minLength: 0)
                Text(Theme.time(length))
                    .font(Theme.label(16, bold: isSelected))
                    .foregroundStyle(isSelected ? .white : Theme.quietText)
            }
            .lineLimit(1)
            .foregroundStyle(isSelected ? .white : Theme.text)
            .padding(.horizontal, 8)
            .frame(width: size.width, height: 25)
            .background(isSelected ? AnyShapeStyle(Theme.selection) : AnyShapeStyle(Self.plain))
            .clipped()
            if number > 1 {
                Rectangle().fill(isSelected ? Theme.ink : Theme.quietText).frame(width: isSelected ? 2 : 1)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Track \(number)")
        .accessibilityValue(Theme.time(length))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private static let plain = LinearGradient(
        colors: [Color(white: 0.992), Color(red: 0.812, green: 0.827, blue: 0.847)], startPoint: .top, endPoint: .bottom
    )
}

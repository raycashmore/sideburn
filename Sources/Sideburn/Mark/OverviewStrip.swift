import SideburnMix
import SwiftUI

/// The whole recording. Click or drag to go to any point; drag a marker to move it.
/// Click a track's label to go to its start.
struct OverviewStrip: View {
    let session: MixSession
    let open: MixSession.OpenMix
    let selected: Int
    @State private var drag = Drag.none

    private enum Drag: Equatable {
        case none, movingPlayhead
        case pressing(marker: Int?)
        case movingMarker(Int)
    }

    private let size = CGSize(width: 752, height: 72)
    private let labelHeight: CGFloat = 25
    /// How close a drag must start to a marker to move it. In an hour-long mix, a point is five seconds.
    private let reach: CGFloat = 8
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
            if session.selectedMarker == nil {
                Rectangle().fill(Theme.named).frame(width: 2, height: size.height).at(x(open.player.playhead) - 1, 0)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .modifier(WaveCard())
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if drag == .none { drag = begin(at: value.startLocation) }
                    if case .pressing(let marker) = drag, abs(value.translation.width) >= 2 {
                        if let marker { session.select(marker) }
                        drag = marker.map(Drag.movingMarker) ?? .movingPlayhead
                    }
                    switch drag {
                    case .movingMarker(let index): session.moveMarker(of: index, to: frame(value.location.x))
                    case .movingPlayhead: session.movePlayhead(to: frame(value.location.x))
                    case .none, .pressing: break
                    }
                }
                .onEnded { value in
                    if case .pressing = drag { click(at: value.startLocation) }
                    drag = .none
                    withAnimation(.easeOut(duration: 0.2)) { session.endMove() }
                })
    }

    /// The playhead moves at once. On a marker or a label, it depends whether this becomes a drag.
    private func begin(at point: CGPoint) -> Drag {
        let toPlayhead = session.selectedMarker == nil ? abs(x(open.player.playhead) - point.x) : .infinity
        let marker = mix.tracks.indices.dropFirst()
            .map { (index: $0, distance: abs(x(mix.tracks[$0].start) - point.x)) }
            .filter { $0.distance <= reach && $0.distance < toPlayhead }
            .min { $0.distance < $1.distance }
        return marker != nil || point.y < labelHeight ? .pressing(marker: marker?.index) : .movingPlayhead
    }

    private func click(at point: CGPoint) {
        if point.y < labelHeight {
            session.select(mix.index(at: frame(point.x)))
        } else {
            session.movePlayhead(to: frame(point.x))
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

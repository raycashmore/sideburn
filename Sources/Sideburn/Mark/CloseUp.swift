import SideburnMix
import SwiftUI

/// A close-up of the playhead, which follows the mix as it plays.
/// Click to go to a point, drag the waveform past the playhead, or drag a marker to move it.
/// The dark marker starts the track you are in, and is the one Remove Marker takes away.
struct CloseUp: View {
    let session: MixSession
    let open: MixSession.OpenMix
    @State private var drag = Drag.none
    /// Holds the waveform still under the pointer during a press or a marker drag.
    @State private var heldFirstSecond: Double?

    private enum Drag: Equatable {
        case none, movingMarker
        case pressing(marker: Int?)
        case pullingWaveform(lastX: CGFloat)
    }

    private let size = CGSize(width: 752, height: 116)
    private let secondsPerBar = 0.1
    private let markerWidth: CGFloat = 38
    private let playheadX: CGFloat = 338
    private var pointsPerSecond: Double { WaveBars.spacing / secondsPerBar }

    var body: some View {
        Group {
            if open.player.playing == .mix {
                TimelineView(.animation) { _ in waveform(at: open.player.position) }
            } else {
                waveform(at: open.mix.seconds(open.player.playhead))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .modifier(WaveCard())
        .contentShape(.rect)
        .gesture(gesture)
    }

    private func waveform(at now: Double) -> some View {
        let firstSecond = heldFirstSecond ?? firstSecond(at: now)
        return ZStack(alignment: .topLeading) {
            WaveBars(waveform: open.waveform, secondsPerBar: secondsPerBar, firstSecond: firstSecond)
                .frame(height: 76).at(0, 28)
            Rectangle().fill(Theme.named).frame(width: 2, height: size.height)
                .at((now - firstSecond) * pointsPerSecond - 1, 0)
                .accessibilityHidden(true)
            ForEach(open.mix.tracks.indices, id: \.self) { index in
                let x = x(of: index, from: firstSecond)
                if x > -size.width && x < size.width + markerWidth {
                    Text("Start of track \(index + 1)")
                        .font(Theme.label(16, bold: true))
                        .foregroundStyle(index == session.selected ? Theme.ink : Theme.wave).at(x + 14, 6)
                    if index > 0 { marker(index).at(x - markerWidth / 2, 0) }
                }
            }
        }
    }

    private func firstSecond(at now: Double) -> Double { now - playheadX / pointsPerSecond }

    private func x(of index: Int, from firstSecond: Double) -> CGFloat {
        (open.mix.seconds(open.mix.tracks[index].start) - firstSecond) * pointsPerSecond
    }

    private func marker(_ index: Int) -> some View {
        let isSelected = index == session.selected
        return ZStack(alignment: .bottom) {
            Rectangle().fill(isSelected ? Theme.ink : Theme.wave).frame(width: isSelected ? 3 : 1)
            Theme.artwork("marker").renderingMode(.template).resizable()
                .frame(width: 20, height: 20)
                .foregroundStyle(isSelected ? .white : Theme.wave)
                .frame(width: markerWidth, height: 28)
                .background(isSelected ? Theme.ink : Theme.lcdPaper, in: .rect(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(isSelected ? Theme.ink : Theme.wave))
        }
        .frame(width: markerWidth, height: size.height)
        .contentShape(.rect)
        .pointerStyle(.columnResize)
        .accessibilityElement()
        .accessibilityLabel("Start of track \(index + 1)")
        .accessibilityValue(Theme.time(open.mix.seconds(open.mix.tracks[index].start)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAdjustableAction { direction in
            session.nudgeMarker(index, bySeconds: direction == .increment ? 0.1 : -0.1)
        }
    }

    private var gesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if drag == .none { press(at: value.startLocation.x) }
                if case .pressing(let marker) = drag, abs(value.translation.width) >= 2 {
                    if marker == nil { heldFirstSecond = nil }
                    drag = marker == nil ? .pullingWaveform(lastX: value.startLocation.x) : .movingMarker
                }
                switch drag {
                case .movingMarker: session.moveMarker(to: frame(at: value.location.x))
                case .pullingWaveform(let lastX):
                    let pulled = (value.location.x - lastX) / pointsPerSecond * open.mix.sampleRate
                    session.movePlayhead(to: open.player.playhead - Int64(pulled))
                    drag = .pullingWaveform(lastX: value.location.x)
                case .none, .pressing: break
                }
            }
            .onEnded { value in
                if case .pressing(let marker) = drag {
                    if let marker {
                        session.select(marker)
                    } else {
                        session.movePlayhead(to: frame(at: value.startLocation.x))
                    }
                }
                drag = .none
                session.endMove()
                withAnimation(.easeOut(duration: 0.25)) { heldFirstSecond = nil }
            }
    }

    private func press(at pointer: CGFloat) {
        let isPlaying = open.player.playing == .mix
        let first = firstSecond(at: isPlaying ? open.player.position : open.mix.seconds(open.player.playhead))
        heldFirstSecond = first
        let distance = { (index: Int) in abs(x(of: index, from: first) - pointer) }
        let nearest = open.mix.tracks.indices.dropFirst().min { distance($0) < distance($1) }
        let marker = nearest.flatMap { distance($0) <= markerWidth / 2 ? $0 : nil }
        if let marker { session.beginMove(of: marker) }
        drag = .pressing(marker: marker)
    }

    private func frame(at x: CGFloat) -> Int64 {
        Int64(((heldFirstSecond ?? 0) + x / pointsPerSecond) * open.mix.sampleRate)
    }
}

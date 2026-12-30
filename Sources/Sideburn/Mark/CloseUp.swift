import SideburnMix
import SwiftUI

/// A close-up of the playhead, which follows the mix as it plays. At a marker, drag the marker to move it.
struct CloseUp: View {
    let session: MixSession
    let open: MixSession.OpenMix
    let marker: Int?
    /// Holds the waveform still under the pointer during a drag.
    @State private var heldFirstSecond: Double?

    private let size = CGSize(width: 752, height: 116)
    private let secondsPerBar = 0.1
    private let markerWidth: CGFloat = 38
    private let restingX: CGFloat = 338
    private var pointsPerSecond: Double { WaveBars.spacing / secondsPerBar }

    private var restingFirstSecond: Double {
        heldFirstSecond ?? firstSecond(at: open.mix.seconds(open.player.playhead))
    }
    private func firstSecond(at second: Double) -> Double { second - restingX / pointsPerSecond }

    var body: some View {
        Group {
            if open.player.playing == .mix {
                TimelineView(.animation) { _ in
                    waveform(from: firstSecond(at: open.player.position))
                }
            } else {
                waveform(from: restingFirstSecond)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .modifier(WaveCard())
        .coordinateSpace(.named("close-up"))
    }

    private func waveform(from firstSecond: Double) -> some View {
        ZStack(alignment: .topLeading) {
            WaveBars(waveform: open.waveform, secondsPerBar: secondsPerBar, firstSecond: firstSecond)
                .frame(height: 76).at(0, 28)
            // Left out when the track before starts in view: the label would sit on the wrong side of its marker.
            if let marker, open.mix.seconds(open.mix.tracks[marker - 1].start) <= max(0, firstSecond) {
                Text("End of track \(marker)")
                    .font(Theme.label(16, bold: true)).foregroundStyle(Theme.quietText).at(12, 6)
            }
            ForEach(open.mix.tracks.indices, id: \.self) { index in
                let x = (open.mix.seconds(open.mix.tracks[index].start) - firstSecond) * pointsPerSecond
                if x > -size.width && x < size.width + markerWidth { trackStart(index, x: x) }
            }
            playhead(from: firstSecond)
        }
    }

    @ViewBuilder private func trackStart(_ index: Int, x: CGFloat) -> some View {
        Text("Start of track \(index + 1)")
            .font(Theme.label(16, bold: true)).foregroundStyle(Theme.ink).at(x + 14, 6)
        if index == marker {
            handle(index).at(x - markerWidth / 2, 0)
        } else {
            Rectangle().fill(Theme.ink).frame(width: 3, height: size.height)
                .frame(width: markerWidth)
                .contentShape(.rect)
                .onTapGesture { session.select(index) }
                .at(x - markerWidth / 2, 0)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func playhead(from firstSecond: Double) -> some View {
        if open.player.playing == .join {
            TimelineView(.animation) { _ in
                playheadLine(x: (open.player.position - firstSecond) * pointsPerSecond)
            }
        } else if marker == nil {
            playheadLine(x: restingX)
        }
    }

    private func playheadLine(x: CGFloat) -> some View {
        Rectangle().fill(Theme.named).frame(width: 2, height: size.height).at(x - 1, 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func handle(_ index: Int) -> some View {
        ZStack(alignment: .bottom) {
            Rectangle().fill(Theme.ink).frame(width: 3)
            Theme.artwork("marker").renderingMode(.template).resizable()
                .frame(width: 20, height: 20)
                .foregroundStyle(.white)
                .frame(width: markerWidth, height: 28)
                .background(Theme.ink, in: .rect(cornerRadius: 4))
        }
        .frame(width: markerWidth, height: size.height)
        .contentShape(.rect)
        .gesture(moveGesture(index))
        .pointerStyle(.columnResize)
        .accessibilityElement()
        .accessibilityLabel("Start of track \(index + 1)")
        .accessibilityValue(Theme.time(open.mix.seconds(open.mix.tracks[index].start)))
        .accessibilityAdjustableAction { direction in
            session.nudgeMarker(bySeconds: direction == .increment ? 0.1 : -0.1)
        }
    }

    private func moveGesture(_ index: Int) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("close-up"))
            .onChanged { value in
                let first = restingFirstSecond
                if heldFirstSecond == nil { heldFirstSecond = first }
                session.moveMarker(
                    of: index, to: Int64((first + value.location.x / pointsPerSecond) * open.mix.sampleRate))
            }
            .onEnded { _ in
                session.endMove()
                withAnimation(.easeOut(duration: 0.25)) { heldFirstSecond = nil }
            }
    }
}

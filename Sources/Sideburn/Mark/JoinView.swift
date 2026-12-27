import SideburnMix
import SwiftUI

/// A close-up of where the selected track starts. Drag the marker to move it.
struct JoinView: View {
    let session: MixSession
    let open: MixSession.OpenMix
    let index: Int
    /// Holds the waveform still under the pointer during a drag.
    @State private var heldFirstSecond: Double?

    private let size = CGSize(width: 752, height: 116)
    private let secondsPerBar = 0.1
    private let markerWidth: CGFloat = 38
    private let restingMarkerX: CGFloat = 338
    private var pointsPerSecond: Double { WaveBars.spacing / secondsPerBar }

    private var start: Double { open.mix.seconds(open.mix.tracks[index].start) }
    private var firstSecond: Double { heldFirstSecond ?? start - restingMarkerX / pointsPerSecond }
    private func x(_ second: Double) -> CGFloat { (second - firstSecond) * pointsPerSecond }

    var body: some View {
        ZStack(alignment: .topLeading) {
            WaveBars(waveform: open.waveform, secondsPerBar: secondsPerBar, firstSecond: firstSecond)
                .frame(height: 76).at(0, 28)
            if index > 0 {
                Text("End of track \(index)")
                    .font(Theme.label(16, bold: true)).foregroundStyle(Theme.quietText).at(12, 6)
            }
            Text("Start of track \(index + 1)")
                .font(Theme.label(16, bold: true)).foregroundStyle(Theme.ink).at(x(start) + 14, 6)
            playhead
            marker.at(x(start) - markerWidth / 2, 0)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .modifier(WaveCard())
        .coordinateSpace(.named("join"))
    }

    @ViewBuilder private var playhead: some View {
        if open.player.isPlaying {
            TimelineView(.animation) { _ in
                Rectangle().fill(Theme.named).frame(width: 1, height: size.height).at(x(open.player.position), 0)
            }
            .accessibilityHidden(true)
        }
    }

    private var marker: some View {
        ZStack(alignment: .bottom) {
            Rectangle().fill(Theme.ink).frame(width: 3)
            if index > 0 {
                Theme.artwork("marker").renderingMode(.template).resizable()
                    .frame(width: 20, height: 20)
                    .foregroundStyle(.white)
                    .frame(width: markerWidth, height: 28)
                    .background(Theme.ink, in: .rect(cornerRadius: 4))
            }
        }
        .frame(width: markerWidth, height: size.height)
        .contentShape(.rect)
        .gesture(moveGesture, isEnabled: index > 0)
        .pointerStyle(index > 0 ? .columnResize : nil)
        .accessibilityElement()
        .accessibilityLabel("Start of track \(index + 1)")
        .accessibilityValue(Theme.time(start))
        .accessibilityAdjustableAction { direction in
            session.nudgeMarker(bySeconds: direction == .increment ? 0.1 : -0.1)
        }
    }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("join"))
            .onChanged { value in
                if heldFirstSecond == nil { heldFirstSecond = firstSecond }
                session.moveMarker(
                    of: index, to: Int64((firstSecond + value.location.x / pointsPerSecond) * open.mix.sampleRate))
            }
            .onEnded { _ in
                session.endMove()
                withAnimation(.easeOut(duration: 0.25)) { heldFirstSecond = nil }
            }
    }
}

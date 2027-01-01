import SideburnCapture
import SideburnMix
import SwiftUI

/// The green LCD. It shows the selected track and where it sits on the disc.
struct DeckDisplay: View {
    let session: MixSession

    private struct Readout {
        var track = "--"
        var timeLabel = "TIME"
        var time = "00:00"
        var message = "PRESS RECORD"
        var detail = ""
    }

    var body: some View {
        let readout = readout
        ZStack(alignment: .topLeading) {
            glass
            StepTabs(session: session).at(20, 6)
            Rectangle().fill(Theme.segment.opacity(0.25)).frame(width: 752, height: 1).at(20, 36)
            Group {
                caption("TRACK").at(22, 41)
                digits(readout.track, ghost: "88").at(20, 65)
                caption(readout.timeLabel).at(146, 41)
                digits(readout.time, ghost: "88:88").at(144, 65)
                // The levels need the room below.
                ScrollingMessage(text: readout.message, size: isRecording ? 38 : 46).at(370, isRecording ? 38 : 48)
                Text(readout.detail)
                    .font(Theme.label(18))
                    .foregroundStyle(Theme.caption)
                    .lineLimit(1)
                    .frame(width: 398, alignment: .leading)
                    .at(374, isRecording ? 77 : 104)
            }
            .accessibilityElement(children: .combine)
            if let live = session.live {
                LevelMeters(left: live.left, right: live.right).at(370, 102)
                DiscScale(mix: live.mix, selected: live.mix.tracks.count - 1, isRecording: true).at(20, 150)
            } else {
                DiscScale(mix: session.open?.mix, selected: session.selected).at(20, 150)
            }
        }
        .frame(width: 792, height: 200, alignment: .topLeading)
    }

    private var isRecording: Bool { session.live != nil }

    private func readout(of live: LiveRecording) -> Readout {
        var readout = Readout(
            track: String(format: "%02d", live.mix.tracks.count),
            time: Theme.time(live.secondsIntoTrack, padded: true), message: "RECORDING")
        guard live.isRunning else {
            readout.message = "STARTING"
            return readout
        }
        let left = live.secondsLeftOnDisc
        readout.detail = left >= 0 ? "\(Theme.time(left)) left on the disc" : "\(Theme.time(-left)) too long for a disc"
        if let silence = live.silence {
            readout.message = "NO SOUND"
            readout.detail =
                switch silence {
                case .nothingPlaying: "No app is playing"
                case .blocked: "Blocked by the app or Privacy settings?"
                }
        }
        return readout
    }

    private var readout: Readout {
        if let live = session.live { return readout(of: live) }
        var readout = Readout()
        if let open = session.open {
            let mix = open.mix
            let index = session.selected
            let track = mix.tracks[index]
            if session.step != .record { readout.track = String(format: "%02d", index + 1) }
            switch session.step {
            case .record:
                readout.timeLabel = "LENGTH"
                readout.time = Theme.time(mix.seconds(mix.length), padded: true)
                readout.message = open.name.uppercased()
            case .mark:
                readout.time = Theme.time(session.secondsIntoTrack, padded: true)
                readout.message = "TRACK \(index + 1)"
            case .name:
                readout.timeLabel = "LENGTH"
                readout.time = Theme.time(mix.lengthInSeconds(of: index), padded: true)
                readout.message = track.isNamed ? track.title.uppercased() : "TRACK \(index + 1)"
                readout.detail = track.artist
            }
        }
        if session.isReading {
            readout = Readout(message: "READING")
        } else if let problem = session.problem {
            readout.message = problem.headline
            readout.detail = problem.detail
        }
        return readout
    }

    private var glass: some View {
        RoundedRectangle(cornerRadius: 9)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.753, green: 0.792, blue: 0.631), Color(red: 0.839, green: 0.875, blue: 0.722),
                        Color(red: 0.894, green: 0.922, blue: 0.788),
                    ], startPoint: .top, endPoint: .bottom
                )
                .shadow(.inner(color: .black.opacity(0.4), radius: 4.5, y: 4))
            )
            .strokeBorder(Color(red: 0.239, green: 0.271, blue: 0.212), lineWidth: 2.5)
            .shadow(color: .white.opacity(0.8), radius: 0, y: 1)
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(Theme.label(13, bold: true)).foregroundStyle(Theme.caption)
    }

    private func digits(_ text: String, ghost: String) -> some View {
        ZStack(alignment: .leading) {
            Text(ghost).foregroundStyle(Theme.segment.opacity(0.07)).accessibilityHidden(true)
            Text(text).foregroundStyle(Theme.ink)
        }
        .font(Theme.digits)
        .fixedSize()
    }
}

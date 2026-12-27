import SideburnMix
import SwiftUI

/// The green LCD. It shows the selected track and where it sits on the disc.
struct DeckDisplay: View {
    let session: MixSession

    private struct Readout {
        var track = "--"
        var timeLabel = "TIME"
        var time = "00:00"
        var message = "NO RECORDING"
        var detail = ""
    }

    var body: some View {
        let readout = readout
        ZStack(alignment: .topLeading) {
            glass
            stepWords.at(22, 12)
            Rectangle().fill(Theme.segment.opacity(0.25)).frame(width: 752, height: 1).at(20, 36)
            Group {
                caption("TRACK").at(22, 41)
                digits(readout.track, ghost: "88").at(20, 65)
                caption(readout.timeLabel).at(146, 41)
                digits(readout.time, ghost: "88:88").at(144, 65)
                ScrollingMessage(text: readout.message).at(370, 48)
                Text(readout.detail)
                    .font(Theme.label(18))
                    .foregroundStyle(Theme.caption)
                    .lineLimit(1)
                    .frame(width: 398, alignment: .leading)
                    .at(374, 104)
            }
            .accessibilityElement(children: .combine)
            DiscScale(mix: session.open?.mix, selected: session.selected).at(20, 150)
        }
        .frame(width: 792, height: 200, alignment: .topLeading)
    }

    private var readout: Readout {
        var readout = Readout()
        if let mix = session.open?.mix {
            let index = session.selected
            let track = mix.tracks[index]
            readout.track = String(format: "%02d", index + 1)
            switch session.step {
            case .mark:
                readout.timeLabel = "STARTS AT"
                readout.time = Theme.time(mix.seconds(track.start), padded: true)
                readout.message = "TRACK \(index + 1) START"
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

    /// Only the current step is lit. The rest are the unlit words of the whole deck.
    private var stepWords: some View {
        let lit: MixSession.Step? = session.open == nil ? nil : session.step
        return HStack(spacing: 13) {
            Circle().frame(width: 12, height: 12).padding(.trailing, -8)
            ForEach(Self.words, id: \.text) { word in
                if word.text == "CD-R" { Spacer(minLength: 0) }
                Text(word.text)
                    .foregroundStyle(word.step != nil && word.step == lit ? Theme.ink : Self.unlit)
            }
        }
        .font(Theme.label(17, bold: true))
        .foregroundStyle(Self.unlit)
        .frame(width: 748, height: 20)
        .accessibilityHidden(true)
    }

    private static let unlit = Theme.segment.opacity(0.5)

    private static let words: [(text: String, step: MixSession.Step?)] = [
        ("REC", nil), ("PAUSE", nil), ("MARK", .mark), ("NAME", .name), ("BURN", nil), ("NO SOUND", nil),
        ("DISC ERROR", nil), ("CD-R", nil), ("AUDIO CD", nil),
    ]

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

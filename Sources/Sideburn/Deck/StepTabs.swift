import SwiftUI

/// The steps of making a disc, along the top of the display. Click a lit word to go to that step.
struct StepTabs: View {
    let session: MixSession

    private var isRecording: Bool { session.live?.isRunning == true }

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(isRecording ? Theme.red : Theme.segment.opacity(0.5)).frame(width: 12, height: 12)
            tab("REC", .record)
            tab("MARK", .mark)
            tab("NAME", .name)
            unlit("BURN")
            Spacer(minLength: 0)
            unlit("CD-R")
            unlit("AUDIO CD")
        }
        .font(Theme.label(17, bold: true))
        .foregroundStyle(Theme.segment.opacity(0.5))
        .frame(width: 752, height: 26)
    }

    @ViewBuilder private func tab(_ title: String, _ step: MixSession.Step) -> some View {
        if (session.open == nil || session.live != nil) && step != .record {
            unlit(title)
        } else {
            let isCurrent = session.step == step
            Button {
                session.show(step)
            } label: {
                word(title)
                    .foregroundStyle(isCurrent ? Theme.lcdPaper : Theme.ink)
                    .background(isCurrent ? (isRecording ? Theme.red : Theme.ink) : .clear, in: .rect(cornerRadius: 4))
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
        }
    }

    /// Part of the deck, but nothing to go to yet.
    private func unlit(_ title: String) -> some View { word(title).accessibilityHidden(true) }

    private func word(_ title: String) -> some View {
        Text(title).padding(.horizontal, 9).frame(height: 26)
    }
}

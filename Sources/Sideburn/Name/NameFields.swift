import SideburnMix
import SwiftUI

/// The song and artist of one track. Return moves from Song to Artist, then to the next track.
struct NameFields: View {
    let session: MixSession
    let mix: Mix
    let index: Int

    private enum Field { case title, artist }
    @FocusState private var focus: Field?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            field(
                "Song",
                text: Binding {
                    mix.tracks[index].title
                } set: {
                    session.name(index, title: $0)
                }
            )
            .focused($focus, equals: .title)
            .onSubmit { focus = .artist }
            field(
                "Artist",
                text: Binding {
                    mix.tracks[index].artist
                } set: {
                    session.name(index, artist: $0)
                }
            )
            .focused($focus, equals: .artist)
            .onSubmit { if index + 1 < mix.tracks.count { session.select(index + 1) } }
        }
        .padding(.top, 28)
        .padding(.leading, 35)
        .frame(maxHeight: .infinity, alignment: .top)
        .onAppear { focus = .title }
    }

    private func field(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(Theme.label(16, bold: true))
                .foregroundStyle(Theme.quietText)
                .accessibilityHidden(true)
            TextField(label, text: text, prompt: Text(verbatim: ""))
                .textFieldStyle(.plain)
                .font(Theme.label(21, bold: true))
                .padding(.horizontal, 12)
                .frame(width: 432, height: 44)
                .background(
                    .white.shadow(.inner(color: .black.opacity(0.13), radius: 1.5, y: 1)), in: .rect(cornerRadius: 5)
                )
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color(red: 0.49, green: 0.533, blue: 0.58)))
        }
    }
}

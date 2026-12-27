import SwiftUI

@main
struct SideburnApp: App {
    @State private var session = MixSession()

    var body: some Scene {
        Window("Sideburn", id: "deck") {
            DeckView(session: session)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open a Recording…") { session.chooseRecording() }
                    .keyboardShortcut("o")
            }
        }
    }
}

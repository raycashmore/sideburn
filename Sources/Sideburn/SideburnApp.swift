import SwiftUI

@main
struct SideburnApp: App {
    @State private var session = MixSession()

    var body: some Scene {
        Window("Sideburn", id: "deck") {
            DeckView(session: session)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    session.finishBeforeQuitting()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Recording") { session.show(.record) }
                    .keyboardShortcut("n")
                    .disabled(session.live != nil)
                Button("Open a Recording…") { session.chooseRecording() }
                    .keyboardShortcut("o")
                    .disabled(session.live != nil)
            }
        }
    }
}

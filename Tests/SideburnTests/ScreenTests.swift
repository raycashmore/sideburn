import AppKit
import SwiftUI
import Testing

@testable import Sideburn

/// Draws the real screens in a real window, because some crashes only happen while SwiftUI redraws.
///
/// `scripts/screenshots.sh` sets `SIDEBURN_SCREENSHOTS` to keep the pictures.
@MainActor @Suite(.serialized) final class ScreenTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var recorder: FakeRecorder?
    private lazy var session = MixSession(recordings: folder) { [unowned self] url, onFailure in
        let recorder = FakeRecorder(url: url, onFailure: onFailure)
        self.recorder = recorder
        return recorder
    }
    private let window = NSWindow(
        contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
    private let pictures = ProcessInfo.processInfo.environment["SIDEBURN_SCREENSHOTS"].map(URL.init(fileURLWithPath:))

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if pictures != nil { try useBuiltApp() }
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.contentView = NSHostingView(rootView: DeckView(session: session))
        window.orderFront(nil)
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    @Test(.timeLimit(.minutes(1))) func everyScreenDraws() async throws {
        defer { window.close() }
        try await draw("start")
        let recording = folder.appending(path: "Summer Signal.caf")
        try writeRecording(to: recording)
        try await session.finishOpening(recording)
        try await draw("unmarked")
        // The recording is silent here, so drawing the screens makes no sound.
        session.movePlayhead(to: 74_000)
        session.play()
        try await draw("playing")
        session.stop()
        session.movePlayhead(to: 0)
        session.addMarker()
        try await draw("marked")
        session.movePlayhead(to: 13 * 8000)
        try await draw("past-marker")
        session.addMarker()
        try await draw("two-markers")
        try press("\u{7F}", keyCode: 51)
        #expect(session.markerToRemove == 2)
        try await draw("remove-marker")
        try press("\u{1B}", keyCode: 53)
        #expect(session.markerToRemove == nil)
        try await draw("remove-cancelled")
        try press("\u{7F}", keyCode: 51)
        try await draw("remove-marker-again")
        try press("\r", keyCode: 36)
        #expect(session.open?.mix.tracks.count == 2)
        try await draw("marker-removed")
        session.movePlayhead(to: 15 * 8000)
        session.addMarker()
        session.show(.name)
        session.select(1)
        session.name(1, title: "Headlights")
        session.name(1, artist: "Nova Club")
        try await draw("named")
        try press("\u{7F}", keyCode: 51)
        #expect(session.markerToRemove == nil, "Delete edits the name")
        session.show(.record)
        try await draw("back-to-start")
        session.show(.mark)
        try await draw("marked-again")
        try await drawRecording()
    }

    private func drawRecording() async throws {
        session.show(.record)
        session.record()
        let live = try #require(session.live)
        while !live.isRunning { try await Task.sleep(for: .milliseconds(5)) }
        try await draw("recording-begins")
        let recorder = try #require(recorder)
        for minutes in [3.7, 7.9, 12, 16.4, 20.3] {
            recorder.hear(seconds: minutes * 60, level: 0.45)
            try await Task.sleep(for: .milliseconds(150))
            live.addMarker()
        }
        recorder.hear(seconds: 22.43 * 60, level: 0.45)
        try await draw("recording")
        recorder.hear(seconds: 22.55 * 60, level: 0, silence: .nothingPlaying)
        try await Task.sleep(for: .seconds(1.5))
        try await draw("no-sound")
        recorder.hear(seconds: 22.55 * 60, level: 0, silence: .blocked)
        try await draw("no-sound-blocked")
        recorder.hear(seconds: 81.2 * 60, level: 1.2)
        try await draw("too-long")
        // The pretend recording is much shorter than it claimed, so its markers can't be opened.
        session.stopRecording()
        while session.live != nil || session.isReading { try await Task.sleep(for: .milliseconds(5)) }
        try await draw("cannot-open")
    }

    /// What the window does with a key before it reaches a text field.
    private func press(_ characters: String, keyCode: UInt16) throws {
        let event = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false,
                keyCode: keyCode))
        _ = window.performKeyEquivalent(with: event)
    }

    private func draw(_ name: String) async throws {
        try await Task.sleep(for: .milliseconds(300))
        // The app's window follows the deck's size. This one has to be told.
        window.setContentSize(try #require(window.contentView).fittingSize)
        let view = try #require(window.contentView?.superview)
        let picture = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: picture)
        guard let pictures else { return }
        let png = try #require(picture.representation(using: .png, properties: [:]))
        try png.write(to: pictures.appending(path: "\(name).png"))
    }

    private func useBuiltApp() throws {
        let repo = URL(fileURLWithPath: #filePath).appending(path: "../../..").standardizedFileURL
        let app = try #require(Bundle(url: repo.appending(path: "build/Sideburn.app")))
        Theme.resources = app
        let fonts = try #require(app.urls(forResourcesWithExtension: "ttf", subdirectory: nil))
        CTFontManagerRegisterFontURLs(fonts as CFArray, .process, true, nil)
    }
}

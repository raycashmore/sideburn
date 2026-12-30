import AppKit
import SwiftUI
import Testing

@testable import Sideburn

/// Draws the real screens in a real window, because some crashes only happen while SwiftUI redraws.
///
/// `scripts/screenshots.sh` sets `SIDEBURN_SCREENSHOTS` to keep the pictures.
@MainActor @Suite(.serialized) final class ScreenTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private let session = MixSession()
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
        session.addMarker()
        try await draw("marked")
        session.movePlayhead(to: 13 * 8000)
        try await draw("past-marker")
        session.addMarker()
        try await draw("two-markers")
        session.show(.name)
        session.select(1)
        session.name(1, title: "Headlights")
        session.name(1, artist: "Nova Club")
        try await draw("named")
        session.show(.mark)
        session.removeMarker()
        try await draw("marker-removed")
        #expect(session.open?.mix.tracks.count == 2)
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

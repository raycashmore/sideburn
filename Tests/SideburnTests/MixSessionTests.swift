import AVFAudio
import Foundation
import SideburnMix
import Testing
@testable import Sideburn

@MainActor @Suite final class MixSessionTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private let session = MixSession()
    private let undo = UndoManager()
    private var starts: [Double] { session.open.map { open in open.mix.tracks.map { open.mix.seconds($0.start) } } ?? [] }

    init() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        undo.groupsByEvent = false
        session.undoManager = undo
        try await openRecording("take")
    }

    deinit {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
        try? FileManager.default.removeItem(at: folder)
    }

    /// Twenty silent seconds.
    private func openRecording(_ name: String) async throws {
        let url = folder.appending(path: "\(name).caf")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 2))
        do {
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 160_000))
            buffer.frameLength = 160_000
            try file.write(from: buffer)
        }
        session.openRecording(at: url)
        while session.isReading { try await Task.sleep(for: .milliseconds(5)) }
    }

    private func step(_ action: () -> Void) {
        undo.beginUndoGrouping()
        action()
        undo.endUndoGrouping()
    }

    @Test func undoAndRedoRetraceMarkerChanges() {
        step { session.addMarker() }
        step { session.nudgeMarker(bySeconds: 2) }
        step { session.removeSelectedMarker() }
        #expect(starts == [0])

        undo.undo()
        #expect(starts == [0, 12])
        undo.undo()
        #expect(starts == [0, 10])
        undo.undo()
        #expect(starts == [0])
        #expect(undo.redoActionName == "Add Marker")
        undo.redo()
        undo.redo()
        #expect(starts == [0, 12])
    }

    @Test func undoWhileNamingLeavesMarkersAlone() {
        step { session.addMarker() }
        session.show(.name)
        session.name(1, title: "Headlights")
        #expect(!undo.canUndo)
    }

    @Test func undoDuringADragDoesNotMoveAnotherMarker() {
        step { session.addMarker() }
        session.moveMarker(of: 1, to: 96_000)
        undo.undo()
        session.moveMarker(of: 1, to: 100_000)
        session.endMove()
        #expect(starts == [0])
        #expect(undo.canRedo)
    }

    @Test func anUnsavedChangeStaysOnTheDisplayUntilItIsSaved() async throws {
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        step { session.addMarker() }
        #expect(session.problem?.headline == "NOT SAVED")
        session.listenToJoin()
        #expect(session.problem?.headline == "NOT SAVED")
        session.openRecording(at: folder.appending(path: "other.caf"))
        #expect(session.open?.name == "take")

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
        session.name(1, title: "Headlights")
        #expect(session.problem == nil)
    }
}

import Foundation
import SideburnMix
import Testing

@testable import Sideburn

@MainActor @Suite final class MixSessionTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private let session = MixSession()
    private let undo = UndoManager()
    private var starts: [Double] {
        session.open.map { open in open.mix.tracks.map { open.mix.seconds($0.start) } } ?? []
    }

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

    private func openRecording(_ name: String) async throws {
        let url = folder.appending(path: "\(name).caf")
        try writeRecording(to: url)
        try await session.finishOpening(url)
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

    @Test func markersGoWhereYouAreAndThereIsNoLimit() {
        #expect(session.selectedMarker == nil)
        for seconds in [5, 14, 9.5] {
            session.movePlayhead(to: Int64(seconds * 8000))
            step { session.addMarker() }
        }
        #expect(starts == [0, 5, 9.5, 14])
        #expect(session.selectedMarker == 2)
    }

    @Test func addingAgainAtAMarkerSplitsTheRestOfTheTrack() {
        step { session.addMarker() }
        step { session.addMarker() }
        #expect(starts == [0, 10, 15])
        step { session.addMarker() }
        #expect(starts == [0, 10, 15])
        #expect(!session.canAddMarker)
    }

    @Test func aRemovedMarkerLeavesYouWhereItWas() {
        session.movePlayhead(to: 7 * 8000)
        step { session.addMarker() }
        step { session.removeSelectedMarker() }
        #expect(starts == [0])
        step { session.addMarker() }
        #expect(starts == [0, 7])
    }

    @Test func markerKeysDoNothingAwayFromAMarker() {
        step { session.addMarker() }
        session.movePlayhead(to: 13 * 8000)
        session.nudgeMarker(bySeconds: 1)
        session.removeSelectedMarker()
        #expect(starts == [0, 10])
        #expect(session.selected == 1)
    }

    @Test func undoingAMoveWorksFromAnywhere() {
        step { session.addMarker() }
        step { session.nudgeMarker(bySeconds: 2) }
        session.movePlayhead(to: 0)
        undo.undo()
        #expect(starts == [0, 10])
        #expect(session.selectedMarker == 1)
    }

    /// Needs a sound output, which the CI machines may not have. It plays silence.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CI"] == nil), .timeLimit(.minutes(1)))
    func markersGoInWhileTheMixPlays() async throws {
        let url = folder.appending(path: "silent.caf")
        try writeRecording(to: url, volume: 0)
        try await session.finishOpening(url)
        let player = try #require(session.open?.player)

        session.listenToMix()
        step { session.addMarker() }
        #expect(starts == [0], "Too close to the start for a CD")
        session.movePlayhead(to: 8 * 8000)
        step { session.addMarker() }
        #expect(starts == [0, 8])
        #expect(player.playing == .mix)

        session.movePlayhead(to: 156_000)
        while player.playing != nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(session.selected == 1, "Rests at the end, in the last track")

        session.select(1)
        session.listenToJoin()
        try await Task.sleep(for: .milliseconds(200))
        #expect(player.playing == .join)
        player.stop()
        #expect(player.playhead == 8 * 8000)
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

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
        step { session.nudgeMarker(1, bySeconds: 2) }
        step { session.removeMarker() }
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
        for seconds in [5, 14, 9.5] {
            session.movePlayhead(to: Int64(seconds * 8000))
            step { session.addMarker() }
        }
        #expect(starts == [0, 5, 9.5, 14])
        #expect(session.selected == 2)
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
        step { session.removeMarker() }
        #expect(starts == [0])
        step { session.addMarker() }
        #expect(starts == [0, 7])
    }

    @Test func removeTakesAwayTheStartOfTheTrackYouAreIn() {
        for seconds in [5, 14] {
            session.movePlayhead(to: Int64(seconds * 8000))
            step { session.addMarker() }
        }
        session.movePlayhead(to: 9 * 8000)
        step { session.removeMarker() }
        #expect(starts == [0, 14])
        step { session.removeMarker() }
        #expect(starts == [0, 14], "The first track has no marker")
    }

    @Test func removingAsksFirst() {
        for seconds in [5, 14] {
            session.movePlayhead(to: Int64(seconds * 8000))
            step { session.addMarker() }
        }
        session.select(1)
        session.askToRemoveMarker()
        #expect(session.markerToRemove == 1)
        session.cancelRemoval()
        session.confirmRemoval()
        #expect(starts == [0, 5, 14])

        session.askToRemoveMarker()
        step { session.confirmRemoval() }
        #expect(starts == [0, 14])
        #expect(session.markerToRemove == nil)
    }

    @Test func aFailedOpenKeepsTheMix() async throws {
        step { session.addMarker() }
        session.show(.record)
        let broken = folder.appending(path: "broken.caf")
        try Data("not audio".utf8).write(to: broken)
        try await session.finishOpening(broken)
        #expect(session.problem?.headline == "CAN'T OPEN")
        session.show(.mark)
        #expect(session.problem == nil)
        #expect(starts == [0, 10])
    }

    @Test func askingWaitsForADragToFinish() {
        step { session.addMarker() }
        session.beginMove(of: 1)
        session.moveMarker(to: 7 * 8000)
        session.askToRemoveMarker()
        #expect(session.markerToRemove == nil)
        step { session.endMove() }
        #expect(starts == [0, 7])
    }

    @Test func undoWhileAskingDropsTheQuestion() {
        for seconds in [5, 14] {
            session.movePlayhead(to: Int64(seconds * 8000))
            step { session.addMarker() }
        }
        session.askToRemoveMarker()
        undo.undo()
        #expect(session.markerToRemove == nil)
        session.confirmRemoval()
        #expect(starts == [0, 5])
    }

    @Test func goingBackToTheStartKeepsTheMixUntilAnotherOpens() async throws {
        step { session.addMarker() }
        session.show(.record)
        #expect(!undo.canUndo, "The markers are out of sight")
        #expect(starts == [0, 10])
        #expect(session.shown == nil, "Record starts a new recording, so the deck is blank")
        session.show(.name)
        #expect(session.shown?.name == "take")

        session.show(.record)
        try await openRecording("second")
        #expect(session.open?.name == "second")
        #expect(session.step == .mark)
        #expect(starts == [0])
        try await session.finishOpening(folder.appending(path: "take.caf"))
        #expect(starts == [0, 10])
    }

    @Test func timeStartsAgainAtEachMarker() {
        step { session.addMarker() }
        #expect(session.secondsIntoTrack == 0)
        session.movePlayhead(to: 13 * 8000)
        #expect(session.secondsIntoTrack == 3)
        session.movePlayhead(to: 9 * 8000)
        #expect(session.secondsIntoTrack == 9)
    }

    @Test func previousAndNextStepThroughTheTracks() {
        step { session.addMarker() }
        session.movePlayhead(to: 15 * 8000)
        session.previous()
        #expect(session.open?.player.playhead == 80_000)
        session.previous()
        #expect(session.open?.player.playhead == 0)
        session.previous()
        session.next()
        session.next()
        #expect(session.open?.player.playhead == 80_000)
    }

    @Test func undoingAMoveWorksFromAnywhere() {
        step { session.addMarker() }
        step { session.nudgeMarker(1, bySeconds: 2) }
        session.movePlayhead(to: 0)
        undo.undo()
        #expect(starts == [0, 10])
        #expect(session.selected == 1)
    }

    /// Needs a sound output, which the CI machines may not have. It plays silence.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CI"] == nil), .timeLimit(.minutes(1)))
    func markersGoInWhileTheMixPlays() async throws {
        let url = folder.appending(path: "silent.caf")
        try writeRecording(to: url, volume: 0)
        try await session.finishOpening(url)
        let player = try #require(session.open?.player)

        session.play()
        step { session.addMarker() }
        #expect(starts == [0], "Too close to the start for a CD")
        session.movePlayhead(to: 8 * 8000)
        step { session.addMarker() }
        #expect(starts == [0, 8])
        #expect(player.playing == .mix)
        session.askToRemoveMarker()
        #expect(player.playing == nil, "The question stays with the marker you can see")
        step { session.confirmRemoval() }
        session.play()
        undo.undo()
        #expect(starts == [0, 8])
        #expect(player.playing == .mix)

        session.movePlayhead(to: 156_000)
        while player.playing != nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(session.selected == 1, "Rests at the end, in the last track")

        session.show(.name)
        session.play()
        #expect(player.playing == .track)
        session.previous()
        #expect(player.playing == .track)
        #expect(session.selected == 0)
        session.stop()
    }

    @Test func undoWhileNamingLeavesMarkersAlone() {
        step { session.addMarker() }
        session.show(.name)
        session.name(1, title: "Headlights")
        #expect(!undo.canUndo)
    }

    @Test func undoDuringADragDoesNotMoveAnotherMarker() {
        step { session.addMarker() }
        session.beginMove(of: 1)
        session.moveMarker(to: 96_000)
        undo.undo()
        session.moveMarker(to: 100_000)
        session.endMove()
        #expect(starts == [0])
        #expect(undo.canRedo)
    }

    @Test func undoDuringADragPutsTheDraggedMarkerBackFirst() async throws {
        for seconds in [10, 15] {
            session.movePlayhead(to: Int64(seconds * 8000))
            step { session.addMarker() }
        }
        step { session.removeMarker() }
        session.beginMove(of: 1)
        session.moveMarker(to: 16 * 8000)
        undo.undo()
        session.moveMarker(to: 12 * 8000)
        session.endMove()
        #expect(starts == [0, 10, 15])

        try await session.finishOpening(folder.appending(path: "take.caf"))
        #expect(starts == [0, 10, 15])
    }

    @Test func undoingAMoveWhileDraggingAnotherMarkerCancelsTheDrag() {
        for seconds in [6, 13] {
            session.movePlayhead(to: Int64(seconds * 8000))
            step { session.addMarker() }
        }
        step { session.nudgeMarker(1, bySeconds: 1) }
        session.beginMove(of: 2)
        session.moveMarker(to: 15 * 8000)
        undo.undo()
        #expect(starts == [0, 6, 13])
        undo.redo()
        #expect(starts == [0, 7, 13])
    }

    @Test func undoBetweenPressingAndDraggingAMarkerIsSafe() {
        step { session.addMarker() }
        session.beginMove(of: 1)
        undo.undo()
        session.moveMarker(to: 12 * 8000)
        session.endMove()
        session.select(1)
        #expect(starts == [0])
    }

    @Test func addingDuringADragCanBeUndone() {
        step { session.addMarker() }
        session.beginMove(of: 1)
        session.moveMarker(to: 5 * 8000)
        step { session.addMarker() }
        #expect(starts == [0, 5, 10])
        undo.undo()
        #expect(starts == [0, 10])
    }

    @Test func changingStepKeepsAMoveInProgress() async throws {
        step { session.addMarker() }
        session.beginMove(of: 1)
        session.moveMarker(to: 12 * 8000)
        step { session.show(.name) }
        try await session.finishOpening(folder.appending(path: "take.caf"))
        #expect(starts == [0, 12])
    }

    /// Undo in the middle of a drag has crashed, and has saved tracks out of order.
    @Test(arguments: 0..<20) func noMixOfActionsBreaksTheMarkers(seed: UInt64) async throws {
        var dice = Dice(state: seed)
        var history: [String] = []
        for _ in 0..<150 {
            let frame = Int64.random(in: 0..<160_000, using: &dice)
            let index = Int.random(in: 0..<4, using: &dice)
            let actions: [(String, () -> Void)] = [
                ("go to \(frame)", { self.session.movePlayhead(to: frame) }),
                ("add", { self.step { self.session.addMarker() } }),
                ("remove", { self.step { self.session.removeMarker() } }),
                ("press \(index)", { if index > 0 { self.session.beginMove(of: index) } }),
                ("drag to \(frame)", { self.session.moveMarker(to: frame) }),
                ("release", { self.step { self.session.endMove() } }),
                ("select \(index)", { self.session.select(index) }),
                ("undo", { if self.undo.canUndo { self.undo.undo() } }),
                ("redo", { if self.undo.canRedo { self.undo.redo() } }),
            ]
            let (name, action) = actions.randomElement(using: &dice)!
            history.append(name)
            action()
            try #require(zip(starts, starts.dropFirst()).allSatisfy { $1 - $0 >= 4 }, "\(starts) after \(history)")
        }
        step { session.endMove() }
        let expected = starts
        try await session.finishOpening(folder.appending(path: "take.caf"))
        #expect(starts == expected)
    }

    @Test func anUnsavedChangeStaysOnTheDisplayUntilItIsSaved() async throws {
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        step { session.addMarker() }
        #expect(session.problem?.headline == "NOT SAVED")
        session.play()
        #expect(session.problem?.headline == "NOT SAVED")
        session.openRecording(at: folder.appending(path: "other.caf"))
        #expect(session.open?.name == "take")

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
        session.name(1, title: "Headlights")
        #expect(session.problem == nil)
    }
}

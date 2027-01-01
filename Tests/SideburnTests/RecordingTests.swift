import Foundation
import SideburnCapture
import SideburnMix
import Testing

@testable import Sideburn

@MainActor @Suite(.timeLimit(.minutes(1))) final class RecordingTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var recorder: FakeRecorder?
    private var startError: FakeFailure?
    private var failsWhileStarting = false
    private var droppedFrames = 0
    private lazy var session = MixSession(recordings: folder) { [unowned self] url, onFailure in
        let recorder = FakeRecorder(
            url: url, onFailure: onFailure, startError: startError, failsWhileStarting: failsWhileStarting,
            droppedFrames: droppedFrames)
        self.recorder = recorder
        return recorder
    }

    deinit {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
        try? FileManager.default.removeItem(at: folder)
    }

    private func wait(until condition: () -> Bool) async throws {
        while !condition() { try await Task.sleep(for: .milliseconds(5)) }
    }

    private func startRecording() async throws -> (LiveRecording, FakeRecorder) {
        session.record()
        let live = try #require(session.live)
        try await wait { live.isRunning }
        return (live, try #require(recorder))
    }

    private func wait(_ live: LiveRecording, toReach seconds: Double) async throws {
        try await wait { live.mix.seconds(live.mix.length) >= seconds }
    }

    private var starts: [Double]? { session.open.map { open in open.mix.tracks.map { open.mix.seconds($0.start) } } }

    @Test func stoppingGoesStraightToMarkingWithTheMarkersInPlace() async throws {
        let (live, recorder) = try await startRecording()
        recorder.hear(seconds: 9)
        try await wait(live, toReach: 9)
        live.addMarker()
        recorder.hear(seconds: 20)
        try await wait(live, toReach: 20)
        #expect(live.secondsIntoTrack == 11)
        #expect(live.secondsLeftOnDisc == 79 * 60 + 37)

        session.stopRecording()
        try await wait { self.session.step == .mark }
        #expect(recorder.isStopped)
        #expect(session.live == nil)
        #expect(starts == [0, 9])
        #expect(session.problem == nil)
    }

    @Test func markersCloserTogetherThanACDAllowsAreLeftOut() async throws {
        let (live, recorder) = try await startRecording()
        recorder.hear(seconds: 3)
        try await wait(live, toReach: 3)
        live.addMarker()
        #expect(live.mix.tracks.count == 1)
        recorder.hear(seconds: 18)
        try await wait(live, toReach: 18)
        live.addMarker()
        live.addMarker()
        #expect(live.mix.tracks.count == 2)

        session.stopRecording()
        try await wait { self.session.step == .mark }
        #expect(starts == [0], "The last track was too short to keep")
    }

    @Test func markersAreOnDiskBeforeRecordingStops() async throws {
        let (live, recorder) = try await startRecording()
        recorder.hear(seconds: 6)
        try await wait(live, toReach: 6)
        live.addMarker()
        recorder.hear(seconds: 11)
        try await wait(live, toReach: 11)
        let saved = try MixFile(recording: live.url).load(length: 11 * 8000, sampleRate: 8000)
        #expect(saved.tracks.map(\.start) == [0, 48000])
    }

    @Test func nothingElseCanHappenWhileRecording() async throws {
        let other = folder.appending(path: "other.caf")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try writeRecording(to: other)
        try await session.finishOpening(other)
        session.show(.record)

        _ = try await startRecording()
        session.show(.mark)
        #expect(session.step == .record)
        session.openRecording(at: other)
        #expect(!session.isReading)
        session.play()
        #expect(session.open?.player.playing == nil)
        session.stopRecording()
        try await wait { self.session.step == .mark }
        #expect(session.open?.name != "other")
    }

    @Test func recordingOnlyStartsFromRec() async throws {
        let other = folder.appending(path: "other.caf")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try writeRecording(to: other)
        try await session.finishOpening(other)
        session.record()
        #expect(session.live == nil)
    }

    @Test func aFailureKeepsWhatWasRecorded() async throws {
        let (_, recorder) = try await startRecording()
        recorder.fail()
        try await wait { self.session.step == .mark }
        #expect(session.open != nil)
        #expect(session.problem?.headline == "STOPPED EARLY")
        #expect(session.problem?.detail == "The disk is full")
    }

    @Test func aFailureWhileStartingIsNotMissed() async throws {
        failsWhileStarting = true
        session.record()
        try await wait { self.session.step == .mark }
        #expect(session.live == nil)
        #expect(session.problem?.headline == "STOPPED EARLY")
    }

    @Test func savedMarkersSurviveAFullDisk() async throws {
        let (live, recorder) = try await startRecording()
        recorder.hear(seconds: 6)
        try await wait(live, toReach: 6)
        live.addMarker()
        recorder.hear(seconds: 11)
        try await wait(live, toReach: 11)
        // The pretend recording has to exist before the folder stops taking changes.
        try writeRecording(to: live.url)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        recorder.fail()
        try await wait { self.session.step == .mark }
        #expect(session.problem?.headline == "STOPPED EARLY")
        #expect(starts == [0, 6])
    }

    @Test func failingToStartSaysWhy() async throws {
        startError = FakeFailure(description: "Could not start recording")
        session.record()
        try await wait { self.session.live == nil }
        #expect(session.problem?.headline == "CAN'T RECORD")
        #expect(session.step == .record)
    }

    @Test func lostSoundIsReported() async throws {
        droppedFrames = 4000
        _ = try await startRecording()
        session.stopRecording()
        try await wait { self.session.step == .mark }
        #expect(session.problem?.detail == "0.50 seconds are missing")
    }

    @Test func quittingKeepsTheRecordingAndItsMarkers() async throws {
        let (live, recorder) = try await startRecording()
        recorder.hear(seconds: 8)
        try await wait(live, toReach: 8)
        live.addMarker()
        recorder.hear(seconds: 20)
        try await wait(live, toReach: 20)
        session.finishBeforeQuitting()
        #expect(recorder.isStopped)

        let later = MixSession()
        try await later.finishOpening(live.url)
        #expect(later.open?.mix.tracks.map(\.start) == [0, 64000])
    }

    @Test func levelsMatchTheMarksOnTheMeter() {
        #expect(LevelMeters.litSegments(at: -100) == 0)
        #expect(LevelMeters.litSegments(at: -20) == 17)
        #expect(LevelMeters.litSegments(at: 0) == 38)
        #expect(LevelMeters.litSegments(at: 3) == 40)
    }
}

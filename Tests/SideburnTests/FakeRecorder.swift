import Foundation
import SideburnCapture
import Synchronization

@testable import Sideburn

/// Stands in for the sound system. It says whatever it is told to, and leaves a real recording when stopped.
final class FakeRecorder: MixRecorder {
    private struct State {
        var seconds = 0.0
        var level: Float = 0
        var silence: RecordingStatus.Silence?
        var isStopped = false
    }
    private let state = Mutex(State())
    private let url: URL
    private let onFailure: @Sendable (Error) -> Void
    private let startError: FakeFailure?
    private let failsWhileStarting: Bool
    private let summary: RecordingSummary

    init(
        url: URL, onFailure: @escaping @Sendable (Error) -> Void, startError: FakeFailure? = nil,
        failsWhileStarting: Bool = false,
        droppedFrames: Int = 0
    ) {
        self.url = url
        self.onFailure = onFailure
        self.startError = startError
        self.failsWhileStarting = failsWhileStarting
        summary = RecordingSummary(
            seconds: 20, sampleRate: 8000, peak: 1, droppedFrames: droppedFrames, interruptions: 0)
    }

    var isStopped: Bool { state.withLock { $0.isStopped } }

    func hear(seconds: Double, level: Float = 0.5, silence: RecordingStatus.Silence? = nil) {
        state.withLock {
            $0.seconds = seconds
            $0.level = level
            $0.silence = silence
        }
    }

    func fail() { onFailure(FakeFailure(description: "The disk is full")) }

    func start() throws {
        if let startError { throw startError }
        guard failsWhileStarting else { return }
        fail()
        // Long enough for the failure to arrive first.
        Thread.sleep(forTimeInterval: 0.1)
    }

    func status() async -> RecordingStatus? {
        state.withLock {
            RecordingStatus(
                frames: Int64($0.seconds * 8000), sampleRate: 8000, left: $0.level, right: $0.level / 2,
                silence: $0.silence)
        }
    }

    func stop() throws -> RecordingSummary {
        state.withLock { $0.isStopped = true }
        try writeRecording(to: url)
        return summary
    }
}

struct FakeFailure: LocalizedError {
    let description: String
    var errorDescription: String? { description }
}

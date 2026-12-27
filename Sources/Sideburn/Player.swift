import AVFAudio
import Observation

/// Plays part of the recording.
@MainActor @Observable
final class Player {
    private(set) var isPlaying = false
    @ObservationIgnored private let audio: AVAudioPlayer
    @ObservationIgnored private var stopAtEnd: Task<Void, Never>?

    init(recording: URL) throws {
        audio = try AVAudioPlayer(contentsOf: recording)
    }

    /// Seconds into the recording.
    var position: Double { audio.currentTime }

    func play(from start: Double, to end: Double) {
        stop()
        audio.currentTime = max(0, start)
        isPlaying = audio.play()
        stopAtEnd = Task { [weak self] in
            while let self, audio.isPlaying, audio.currentTime < end {
                try? await Task.sleep(for: .milliseconds(20))
                if Task.isCancelled { return }
            }
            self?.stop()
        }
    }

    func stop() {
        stopAtEnd?.cancel()
        stopAtEnd = nil
        audio.stop()
        isPlaying = false
    }
}

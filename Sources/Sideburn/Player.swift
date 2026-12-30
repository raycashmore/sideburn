import AVFAudio
import Observation

/// Plays the recording, and remembers the point you are at in it.
@MainActor @Observable
final class Player {
    enum Passage { case mix, track }

    private(set) var playing: Passage?
    /// In frames. It follows the mix as it plays. Playing one track leaves it where it was.
    private(set) var playhead: Int64 = 0
    @ObservationIgnored private let audio: AVAudioPlayer
    @ObservationIgnored private var stopAtEnd: Task<Void, Never>?

    private var sampleRate: Double { audio.format.sampleRate }

    init(recording: URL) throws {
        audio = try AVAudioPlayer(contentsOf: recording)
    }

    /// What is sounding now, in seconds into the recording.
    var position: Double { audio.currentTime }

    /// Plays from the playhead to the end of the recording. At the end, it starts again.
    func playMix(while mayContinue: @escaping @MainActor () -> Bool) {
        let start = Double(playhead) / sampleRate
        play(.mix, from: audio.duration - start < 0.1 ? 0 : start, to: audio.duration, while: mayContinue)
    }

    func playTrack(from start: Double, to end: Double, while mayContinue: @escaping @MainActor () -> Bool) {
        play(.track, from: start, to: end, while: mayContinue)
    }

    /// Stops at `end`, or as soon as `mayContinue` says no.
    private func play(
        _ passage: Passage, from start: Double, to end: Double, while mayContinue: @escaping @MainActor () -> Bool
    ) {
        stop()
        audio.currentTime = start
        guard audio.play() else { return }
        playing = passage
        stopAtEnd = Task { [weak self] in
            while let self, audio.isPlaying, audio.currentTime < end, mayContinue() {
                followMix()
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
            }
            self?.stop()
        }
    }

    /// The mix keeps playing from the new point. Anything else stops.
    func movePlayhead(to frame: Int64) {
        if playing == .mix {
            audio.currentTime = Double(frame) / sampleRate
        } else {
            stop()
        }
        playhead = frame
    }

    func stop() {
        stopAtEnd?.cancel()
        stopAtEnd = nil
        followMix()
        audio.stop()
        playing = nil
    }

    private func followMix() {
        guard playing == .mix else { return }
        // The audio player goes back to zero when it finishes. The playhead stays at the end.
        let hasFinished = !audio.isPlaying && audio.currentTime == 0
        playhead = Int64((hasFinished ? audio.duration : audio.currentTime) * sampleRate)
    }
}

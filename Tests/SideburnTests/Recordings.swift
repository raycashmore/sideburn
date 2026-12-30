import AVFAudio
import Foundation
import Testing

@testable import Sideburn

/// Twenty seconds: two bursts of sound with a gap between them at ten seconds.
func writeRecording(to url: URL, volume: Float = 1) throws {
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 2))
    let file = try AVAudioFile(forWriting: url, settings: format.settings)
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 160_000))
    buffer.frameLength = 160_000
    let channels = try #require(buffer.floatChannelData)
    for frame in 0..<160_000 {
        let distanceFromGap = abs(Float(frame) / 8000 - 10)
        let sample = distanceFromGap < 1 ? 0 : volume * sin(Float(frame) / 7) * min(1, distanceFromGap / 5)
        channels[0][frame] = sample
        channels[1][frame] = sample
    }
    try file.write(from: buffer)
}

extension MixSession {
    func removeMarker() {
        askToRemoveMarker()
        confirmRemoval()
    }

    func finishOpening(_ url: URL) async throws {
        openRecording(at: url)
        while isReading { try await Task.sleep(for: .milliseconds(5)) }
    }
}

/// Random numbers that repeat for the same seed (SplitMix64).
struct Dice: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

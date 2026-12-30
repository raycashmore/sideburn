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
    func finishOpening(_ url: URL) async throws {
        openRecording(at: url)
        while isReading { try await Task.sleep(for: .milliseconds(5)) }
    }
}

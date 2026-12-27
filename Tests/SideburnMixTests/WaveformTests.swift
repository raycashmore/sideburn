import AVFAudio
import Foundation
import Testing

@testable import SideburnMix

@Suite struct WaveformTests {
    @Test func findsTheQuietGapBetweenTwoSongs() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        try writeRecording(to: url, seconds: 12) { second in
            second < 6 ? (0.2, -0.5) : second < 7 ? (0, 0) : (0.8, 0.1)
        }

        let waveform = try Waveform(recording: url)
        let second: Int64 = 48000
        #expect(waveform.length == 12 * second)
        #expect(waveform.loudest == 0.8)
        #expect(waveform.peak(from: 0, to: 6 * second) == 0.5)
        #expect(waveform.peak(from: 6 * second, to: 7 * second) == 0)
        #expect(waveform.peak(from: 7 * second, to: 12 * second) == 0.8)
        #expect(waveform.peak(from: -5 * second, to: -second) == 0)
        #expect(waveform.peak(from: 12 * second, to: 14 * second) == 0)
    }

    @Test func refusesARecordingThatStoppedBeforeAnySound() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        try writeRecording(to: url, seconds: 0) { _ in (0, 0) }
        #expect(throws: Waveform.Failure.empty) { try Waveform(recording: url) }
    }

    private func writeRecording(to url: URL, seconds: Int, sample: (Int) -> (Float, Float)) throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2))
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        for second in 0..<seconds {
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 48000))
            buffer.frameLength = 48000
            let channels = try #require(buffer.floatChannelData)
            let (left, right) = sample(second)
            for frame in 0..<48000 {
                channels[0][frame] = left
                channels[1][frame] = right
            }
            try file.write(from: buffer)
        }
    }
}

import AVFAudio
import Foundation
import Testing

@testable import SideburnCapture

@Suite struct TakeTests {
    private func deliver(_ samples: [Float], at sampleTime: Double, to take: Take) {
        var samples = samples
        samples.withUnsafeMutableBytes { bytes in
            var buffers = AudioBufferList(
                mNumberBuffers: 1,
                mBuffers: AudioBuffer(
                    mNumberChannels: 2, mDataByteSize: UInt32(bytes.count), mData: bytes.baseAddress))
            var time = AudioTimeStamp()
            time.mSampleTime = sampleTime
            take.receive(&buffers, at: time)
        }
    }

    @Test func savesEverythingDeliveredAndCountsMissingFrames() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        let take = try Take(
            master: MasterFile(url: url, sampleRate: 48000),
            report: { _ in }, onFailure: { Issue.record($0) })

        deliver([0.1, -0.1, 0.2, -0.2], at: 100, to: take)
        deliver([0.5, -0.4], at: 110, to: take)
        let status = take.takeStatus(silence: .blocked)
        let summary = try take.finish(interruptions: 0)

        // The writer may not have saved anything yet, but it never mixes up the sides or invents a level.
        #expect([0, 0.2, 0.5].contains(status.left))
        #expect([0, 0.2, 0.4].contains(status.right))
        #expect(summary.droppedFrames == 8)
        #expect(summary.peak == 0.5)

        let file = try AVAudioFile(forReading: url)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 16))
        try file.read(into: buffer)
        let channels = try #require(buffer.floatChannelData)
        #expect(Array(UnsafeBufferPointer(start: channels[0], count: Int(buffer.frameLength))) == [0.1, 0.2, 0.5])
        #expect(Array(UnsafeBufferPointer(start: channels[1], count: Int(buffer.frameLength))) == [-0.1, -0.2, -0.4])
    }

    @Test func aRecordingThatWasNeverClosedStillOpens() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        let master = try MasterFile(url: url, sampleRate: 48000)
        var samples = [Float](repeating: 0.25, count: 48000 * 2)
        try samples.withUnsafeMutableBufferPointer { try master.write($0) }

        // What a crash would leave behind.
        let left = try AVAudioFile(forReading: url)
        #expect(left.length == 48000)
        try master.close()
    }
}

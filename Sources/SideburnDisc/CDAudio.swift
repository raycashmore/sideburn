import AVFAudio

/// Streams a recording as 44.1 kHz, 16-bit stereo.
///
/// Used from one thread. The converter asks for input on the thread that calls it, though older
/// SDKs can't tell the compiler so.
final class CDAudio: @unchecked Sendable {
    private(set) var clippedSeconds: [Int] = []
    private let source: AVAudioFile
    private let converter: AVAudioConverter
    private let input: AVAudioPCMBuffer
    private var framesWritten = 0
    private var hasEnded = false
    private var readFailure: Error?

    init(source: AVAudioFile) throws {
        guard source.processingFormat.channelCount == 2,
            let format = AVAudioFormat(standardFormatWithSampleRate: DiscLayout.sampleRate, channels: 2),
            let converter = AVAudioConverter(from: source.processingFormat, to: format),
            let input = AVAudioPCMBuffer(pcmFormat: source.processingFormat, frameCapacity: 1 << 16)
        else { throw DiscError(description: "\(source.url.lastPathComponent) can't be converted to CD audio") }
        converter.sampleRateConverterAlgorithm = AVSampleRateConverterAlgorithm_Mastering
        converter.sampleRateConverterQuality = AVAudioQuality.max.rawValue
        self.source = source
        self.converter = converter
        self.input = input
    }

    /// Saves the next stretch of the recording. Past its end there is silence.
    func write(frames: Int, to url: URL) throws {
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: DiscLayout.sampleRate,
            AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: true,
        ]
        let file = try AVAudioFile(
            forWriting: url, settings: settings, commonFormat: .pcmFormatInt16, interleaved: true)
        defer { file.close() }
        var remaining = frames
        while remaining > 0 {
            let count = AVAudioFrameCount(min(remaining, 1 << 16))
            guard let floats = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: count),
                let samples = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: count)
            else { throw CocoaError(.fileWriteUnknown) }
            try convert(into: floats)
            samples.frameLength = count
            quantise(floats, into: samples)
            try file.write(from: samples)
            remaining -= Int(count)
        }
    }

    private func convert(into output: AVAudioPCMBuffer) throws {
        guard !hasEnded else { return }
        var failure: NSError?
        let status = converter.convert(to: output, error: &failure) { [self] _, status in
            guard source.framePosition < source.length else {
                status.pointee = .endOfStream
                return nil
            }
            do {
                try source.read(into: input)
            } catch {
                readFailure = error
                status.pointee = .endOfStream
                return nil
            }
            status.pointee = .haveData
            return input
        }
        if let error = readFailure ?? failure { throw error }
        hasEnded = status == .endOfStream
    }

    /// Cuts samples that are too loud to the maximum, where converting them directly would fail or wrap round.
    private func quantise(_ floats: AVAudioPCMBuffer, into samples: AVAudioPCMBuffer) {
        guard let channels = floats.floatChannelData, let output = samples.int16ChannelData?[0] else { return }
        for frame in 0..<Int(samples.frameLength) {
            for channel in 0..<2 {
                let value = frame < Int(floats.frameLength) ? (channels[channel][frame] * 32768).rounded() : 0
                let limited = min(max(value, -32768), 32767)
                // A sample at exactly full scale loses one step in 32,768, which isn't clipping.
                if abs(value) > 32768 { noteClipping(at: framesWritten + frame) }
                output[frame * 2 + channel] = Int16(limited)
            }
        }
        framesWritten += Int(samples.frameLength)
    }

    private func noteClipping(at frame: Int) {
        let second = frame / Int(DiscLayout.sampleRate)
        if clippedSeconds.last != second { clippedSeconds.append(second) }
    }
}

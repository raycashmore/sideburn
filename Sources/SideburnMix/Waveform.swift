import AVFAudio
import Accelerate

/// The loudest sample in every fiftieth of a second, enough to draw a recording at any zoom.
public struct Waveform: Sendable {
    public enum Failure: Error { case empty }

    public static let peaksPerSecond = 50.0

    public let length: Int64
    public let sampleRate: Double
    public let loudest: Float
    private let peaks: [Float]
    private let framesPerPeak: Int64

    /// Reads the whole recording, so call this away from the main thread.
    public init(recording: URL) throws {
        let file = try AVAudioFile(forReading: recording)
        guard file.length > 0 else { throw Failure.empty }
        let format = file.processingFormat
        let framesPerPeak = AVAudioFrameCount(format.sampleRate / Self.peaksPerSecond)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: framesPerPeak * 256) else {
            throw CocoaError(.fileReadUnknown)
        }

        var peaks: [Float] = []
        while file.framePosition < file.length {
            try file.read(into: buffer)
            guard buffer.frameLength > 0, let channels = buffer.floatChannelData else { break }
            for start in stride(from: 0, to: buffer.frameLength, by: Int(framesPerPeak)) {
                let count = vDSP_Length(min(framesPerPeak, buffer.frameLength - start))
                var peak: Float = 0
                for channel in 0..<Int(format.channelCount) {
                    var channelPeak: Float = 0
                    vDSP_maxmgv(channels[channel] + Int(start), 1, &channelPeak, count)
                    peak = max(peak, channelPeak)
                }
                peaks.append(peak)
            }
        }
        self.peaks = peaks
        self.framesPerPeak = Int64(framesPerPeak)
        length = file.length
        sampleRate = format.sampleRate
        loudest = peaks.max() ?? 0
    }

    /// The loudest sample near a stretch of the recording. Outside it there is only silence.
    public func peak(from start: Int64, to end: Int64) -> Float {
        let first = max(0, Int(start / framesPerPeak))
        let last = min(peaks.count, max(Int(end / framesPerPeak), first + 1))
        guard end > 0, first < last else { return 0 }
        return peaks[first..<last].max() ?? 0
    }
}

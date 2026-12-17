import Synchronization

/// Hands interleaved stereo samples from the audio thread to the file writer.
///
/// One thread writes and one thread reads. Writing never locks or allocates, so
/// it is safe on Core Audio's real-time thread.
final class StereoRing: @unchecked Sendable {
    static let channels = 2

    private let capacity: Int
    private let samples: UnsafeMutableBufferPointer<Float>
    private let writtenFrames = Atomic<Int>(0)
    private let readFrames = Atomic<Int>(0)

    init(capacity: Int) {
        self.capacity = capacity
        samples = .allocate(capacity: capacity * Self.channels)
        samples.initialize(repeating: 0)
    }

    deinit { samples.deallocate() }

    /// Returns false, storing nothing, when the reader has fallen too far behind.
    func write(_ source: UnsafePointer<Float>, frames: Int) -> Bool {
        let written = writtenFrames.load(ordering: .relaxed)
        let read = readFrames.load(ordering: .acquiring)
        guard written - read + frames <= capacity else { return false }

        let start = written % capacity
        let untilEnd = min(frames, capacity - start)
        let base = samples.baseAddress!
        base.advanced(by: start * Self.channels)
            .update(from: source, count: untilEnd * Self.channels)
        base.update(
            from: source.advanced(by: untilEnd * Self.channels),
            count: (frames - untilEnd) * Self.channels)
        writtenFrames.store(written + frames, ordering: .releasing)
        return true
    }

    /// Passes everything waiting to `body`, in order, in one or two pieces.
    func drain(_ body: (UnsafeMutableBufferPointer<Float>) throws -> Void) rethrows {
        let written = writtenFrames.load(ordering: .acquiring)
        var read = readFrames.load(ordering: .relaxed)
        while read < written {
            let start = read % capacity
            let frames = min(written - read, capacity - start)
            let range = start * Self.channels..<(start + frames) * Self.channels
            try body(UnsafeMutableBufferPointer(rebasing: samples[range]))
            read += frames
            readFrames.store(read, ordering: .releasing)
        }
    }
}

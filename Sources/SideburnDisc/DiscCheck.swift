import AVFAudio

/// Compares a finished disc with the audio prepared for it.
public enum DiscCheck {
    /// Drives read audio from slightly too early or late, by the same amount all over the disc.
    static let largestOffset = 3000

    /// Returns the drive's reading offset, in frames. `volume` is the disc as macOS mounts it, one file a track.
    public static func compare(_ disc: PreparedDisc, with volume: URL) throws -> Int {
        let files = try FileManager.default.contentsOfDirectory(at: volume, includingPropertiesForKeys: nil)
            .compactMap { url in Int(url.lastPathComponent.prefix { $0.isNumber }).map { (number: $0, url: url) } }
            .sorted { $0.number < $1.number }
        guard files.map(\.number) == Array(1...disc.tracks.count) else {
            throw DiscError(description: "The disc has \(files.count) tracks, not \(disc.tracks.count)")
        }

        // Each track is compared along with the edges of its neighbours, so the joins are checked too.
        var before: [UInt32] = []
        var expected = try frames(of: disc.tracks[0].url)
        var discOffset: Int?
        for (index, file) in files.enumerated() {
            let next = index + 1 < disc.tracks.count ? try frames(of: disc.tracks[index + 1].url) : []
            let actual = try discFrames(of: file.url)
            guard actual.count == expected.count else {
                throw DiscError(
                    description: "Track \(file.number) is \(actual.count) frames long, not \(expected.count)")
            }
            let surroundings = before + expected + next.prefix(largestOffset)
            let offsets = discOffset.map { [$0] } ?? (0...largestOffset).flatMap { [$0, -$0] }
            guard let offset = offsets.first(where: { matches(actual, surroundings, shift: before.count - $0) })
            else { throw DiscError(description: "Track \(file.number) differs from the prepared mix") }
            discOffset = offset
            before = expected.suffix(largestOffset)
            expected = next
        }
        return discOffset ?? 0
    }

    /// Frames read from beyond either end of the mix have nothing to match.
    private static func matches(_ actual: [UInt32], _ surroundings: [UInt32], shift: Int) -> Bool {
        let first = max(0, -shift)
        let last = min(actual.count, surroundings.count - shift)
        return actual[first..<last].elementsEqual(surroundings[(first + shift)..<(last + shift)])
    }

    /// macOS shows a CD track as a header one sector long, then the disc's own little-endian samples.
    /// `AVAudioFile` skips too far into these files and loses their first 756 frames.
    private static func discFrames(of url: URL) throws -> [UInt32] {
        let data = try Data(contentsOf: url, options: .alwaysMapped)
        let header = DiscLayout.framesPerSector * 4
        guard data.count > header, data[8..<12] == Data("AIFC".utf8) else {
            throw DiscError(description: "\(url.lastPathComponent) isn't a CD track")
        }
        return data.withUnsafeBytes { bytes in
            stride(from: header, to: bytes.count - 3, by: 4).map {
                UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: $0, as: UInt32.self))
            }
        }
    }

    /// Both channels of a frame packed together.
    private static func frames(of url: URL) throws -> [UInt32] {
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatInt16, interleaved: true)
        guard file.processingFormat.channelCount == 2,
            let buffer = AVAudioPCMBuffer(
                pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))
        else { throw DiscError(description: "\(url.lastPathComponent) isn't CD audio") }
        try file.read(into: buffer)
        guard let samples = buffer.int16ChannelData?[0] else { return [] }
        return samples.withMemoryRebound(to: UInt32.self, capacity: Int(buffer.frameLength)) {
            Array(UnsafeBufferPointer(start: $0, count: Int(buffer.frameLength)))
        }
    }
}

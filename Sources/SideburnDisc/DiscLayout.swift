import SideburnMix

/// Where each track sits on the disc, in sectors. A CD plays 75 a second and can only
/// start a track at the beginning of one.
struct DiscLayout: Equatable {
    static let sectorsPerSecond = 75.0
    static let sampleRate = 44100.0
    static let framesPerSector = 588

    /// Each track runs up to the start of the next, so the joins are seamless.
    let tracks: [Range<Int>]

    var sectors: Int { tracks.last?.upperBound ?? 0 }

    /// Markers move back to the start of a sector, a few hundredths of a second at most, so no song loses its first note.
    init(mix: Mix) {
        func sector(_ frame: Int64, _ rule: FloatingPointRoundingRule) -> Int {
            Int((Double(frame) * Self.sectorsPerSecond / mix.sampleRate).rounded(rule))
        }
        var start = 0
        var tracks: [Range<Int>] = []
        for track in mix.tracks.dropFirst() {
            var end = sector(track.start, .down)
            while !Self.macOSKeepsLength(end - start) { end -= 1 }
            tracks.append(start..<end)
            start = end
        }
        var end = sector(mix.length, .up)
        while !Self.macOSKeepsLength(end - start) { end += 1 }
        self.tracks = tracks + [start..<end]
    }

    /// macOS measures a file in floating point, and rounds about one length in twenty up by a
    /// sector. That adds 13 ms of silence before the next song, whatever length the track asks for.
    private static func macOSKeepsLength(_ sectors: Int) -> Bool {
        Int((Double(sectors * framesPerSector) / sampleRate * sectorsPerSecond).rounded(.up)) == sectors
    }
}

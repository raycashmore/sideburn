import AVFAudio
import SideburnMix

/// A mix converted to CD audio, one file a track, ready to burn.
public struct PreparedDisc: Sendable {
    public struct Track: Sendable {
        public let url: URL
        public let sectors: Int
        public let title: String
        public let artist: String
    }

    public let tracks: [Track]
    /// The seconds of the mix that hold samples too loud for a CD, which are cut to its maximum.
    public let clippedSeconds: [Int]

    public var sectors: Int { tracks.reduce(0) { $0 + $1.sectors } }

    /// Converts the whole recording in one pass, then cuts it at the markers, so joins lose nothing.
    public init(recording: URL, in folder: URL) throws {
        let source = try AVAudioFile(forReading: recording)
        let mix = try MixFile(recording: recording).load(
            length: source.length, sampleRate: source.processingFormat.sampleRate)
        let layout = DiscLayout(mix: mix)
        let audio = try CDAudio(source: source)

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        tracks = try zip(mix.tracks, layout.tracks).enumerated().map { index, pair in
            let (track, sectors) = pair
            let url = folder.appending(path: String(format: "%02d.aiff", index + 1))
            try audio.write(frames: sectors.count * DiscLayout.framesPerSector, to: url)
            return Track(url: url, sectors: sectors.count, title: track.title, artist: track.artist)
        }
        clippedSeconds = audio.clippedSeconds
    }
}

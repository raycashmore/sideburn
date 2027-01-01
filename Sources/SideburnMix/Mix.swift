/// One song: where it starts in the recording, in frames, and what it is called.
public struct Track: Codable, Equatable, Sendable {
    public internal(set) var start: Int64
    public var title = ""
    public var artist = ""

    public var isNamed: Bool { !title.isEmpty }
}

/// How a recording is divided into tracks. The recording itself never changes.
///
/// There is always a first track, starting at zero. Every later track starts at a marker.
public struct Mix: Equatable, Sendable {
    /// Audio CDs don't allow shorter tracks.
    static let shortestTrackSeconds = 4.0

    public private(set) var length: Int64
    public let sampleRate: Double
    public private(set) var tracks: [Track]

    private var shortestTrack: Int64 { Int64(Self.shortestTrackSeconds * sampleRate) }

    public init(length: Int64, sampleRate: Double) {
        self.length = length
        self.sampleRate = sampleRate
        tracks = [Track(start: 0)]
    }

    /// Fails when the tracks could not have come from this recording.
    init?(length: Int64, sampleRate: Double, tracks: [Track]) {
        let starts = tracks.map(\.start)
        guard starts.first == 0, starts.allSatisfy({ $0 == 0 || $0 < length }),
            zip(starts, starts.dropFirst()).allSatisfy({ $0 < $1 })
        else { return nil }
        self.length = length
        self.sampleRate = sampleRate
        self.tracks = tracks
    }

    public func end(of index: Int) -> Int64 {
        index + 1 < tracks.count ? tracks[index + 1].start : length
    }

    public func seconds(_ frames: Int64) -> Double { Double(frames) / sampleRate }

    public func lengthInSeconds(of index: Int) -> Double {
        seconds(end(of: index) - tracks[index].start)
    }

    public func index(at frame: Int64) -> Int { tracks.lastIndex { $0.start <= frame } ?? 0 }

    public func middle(of index: Int) -> Int64 { (tracks[index].start + end(of: index)) / 2 }

    /// Both halves must be long enough for a CD.
    public func canAddMarker(at frame: Int64) -> Bool {
        let index = index(at: frame)
        return frame - tracks[index].start >= shortestTrack && end(of: index) - frame >= shortestTrack
    }

    /// Splits the track at this point. The new second half has no name yet.
    public mutating func addMarker(at frame: Int64) {
        guard canAddMarker(at: frame) else { return }
        tracks.insert(Track(start: frame), at: index(at: frame) + 1)
    }

    // MARK: While recording

    /// The recording is now this long.
    public mutating func grow(to length: Int64) { self.length = max(self.length, length) }

    public var canStartTrack: Bool { length - tracks[tracks.count - 1].start >= shortestTrack }

    /// Starts a track at the end of what is recorded so far.
    public mutating func startTrack() {
        guard canStartTrack else { return }
        tracks.append(Track(start: length))
    }

    /// The mix if recording stopped now. A last track too short for a CD joins the one before it.
    public var stoppedHere: Mix {
        var mix = self
        if tracks.count > 1, !canStartTrack { mix.tracks.removeLast() }
        return mix
    }

    // MARK: After recording

    /// Moves where a track starts, stopping short of its neighbours.
    public mutating func moveMarker(of index: Int, to frame: Int64) {
        guard index > 0 else { return }
        let earliest = tracks[index - 1].start + shortestTrack
        let latest = end(of: index) - shortestTrack
        guard earliest <= latest else { return }
        tracks[index].start = min(max(frame, earliest), latest)
    }

    /// Joins a track onto the one before it, and returns what was removed.
    public mutating func removeMarker(of index: Int) -> Track? {
        guard index > 0 else { return nil }
        return tracks.remove(at: index)
    }

    /// Puts back a track that `removeMarker` returned.
    public mutating func restore(_ track: Track, at index: Int) {
        tracks.insert(track, at: index)
    }

    /// A name for a track that has since been removed is dropped.
    public mutating func name(_ index: Int, title: String) {
        guard tracks.indices.contains(index) else { return }
        tracks[index].title = title
    }

    public mutating func name(_ index: Int, artist: String) {
        guard tracks.indices.contains(index) else { return }
        tracks[index].artist = artist
    }
}

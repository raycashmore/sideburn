import Foundation

/// Saves markers and names beside the recording, as `<recording>.sideburn`.
public struct MixFile: Sendable {
    public enum Failure: Error, Equatable {
        case unreadable
        case madeByNewerVersion
        case doesNotFitRecording
    }

    private struct Contents: Codable {
        var version: Int
        var tracks: [Track]
    }

    private struct Version: Decodable {
        var version: Int
    }

    private static let version = 1

    public let url: URL

    public init(recording: URL) {
        url = recording.deletingPathExtension().appendingPathExtension("sideburn")
    }

    /// The saved mix, or a new one if this recording has never been marked.
    public func load(length: Int64, sampleRate: Double) throws -> Mix {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return Mix(length: length, sampleRate: sampleRate)
        }
        let decoder = JSONDecoder()
        guard let version = try? decoder.decode(Version.self, from: data).version else { throw Failure.unreadable }
        guard version <= Self.version else { throw Failure.madeByNewerVersion }
        guard let contents = try? decoder.decode(Contents.self, from: data) else { throw Failure.unreadable }
        guard let mix = Mix(length: length, sampleRate: sampleRate, tracks: contents.tracks) else {
            throw Failure.doesNotFitRecording
        }
        return mix
    }

    public func save(_ mix: Mix) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(Contents(version: Self.version, tracks: mix.tracks)).write(to: url, options: .atomic)
    }
}

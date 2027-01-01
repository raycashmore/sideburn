import AVFAudio
import DiscRecording
import Foundation
import Testing

@testable import SideburnDisc
@testable import SideburnMix

@Suite final class DiscTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    init() throws { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
    deinit { try? FileManager.default.removeItem(at: folder) }

    @Test func tracksStartOnSectorsAtOrJustBeforeTheirMarkers() {
        var mix = Mix(length: 12 * 48000 + 1, sampleRate: 48000)
        mix.addMarker(at: 5 * 48000 + 639)
        let layout = DiscLayout(mix: mix)
        #expect(layout.tracks == [0..<375, 375..<901])
    }

    @Test func lastTrackAvoidsALengthThatMacOSGetsWrong() {
        #expect(DiscLayout(mix: Mix(length: 336 * 640, sampleRate: 48000)).tracks == [0..<337])
    }

    @Test func joinedTracksPlayTheWholeMixInTime() throws {
        func tone(_ second: Double) -> Double { 0.5 * sin(2 * Double.pi * 440 * second) }
        let disc = try prepare(seconds: 12, markers: [5 * 48000 + 321], sample: tone)

        let samples = try disc.tracks.flatMap { try left($0.url) }
        #expect(disc.tracks.map(\.sectors) == [375, 525])
        #expect(samples.count == 12 * 44100)
        // The very ends are left out, where the converter meets the edge of the recording.
        var worst = 0.0
        for frame in 100..<samples.count - 100 {
            let played = Double(samples[frame]) / 32768
            worst = max(worst, abs(played - tone(Double(frame) / 44100)))
        }
        #expect(worst < 0.0001)
        #expect(disc.clippedSeconds.isEmpty)
    }

    @Test func samplesTooLoudForACDStopAtTheMaximum() throws {
        let disc = try prepare(seconds: 8) { $0 >= 3 && $0 < 4 ? ($0 < 3.5 ? 1.6 : -1.6) : 0.1 }

        let samples = try left(disc.tracks[0].url)
        #expect(samples[Int(3.25 * 44100)] == 32767)
        #expect(samples[Int(3.75 * 44100)] == -32768)
        #expect(disc.clippedSeconds == [3])
    }

    @Test func burnsWithNoGapBetweenSongs() throws {
        // macOS would burn a file of 336 sectors as 337, so that marker moves to 335.
        let disc = try prepare(seconds: 12, markers: [336 * 640]) { _ in 0.1 }

        let tracks = try DiscBurner.layout(for: disc)
        #expect(tracks.map { $0.length().sectors() } == [335, 565])
        #expect(tracks.map { $0.preGap().sectors() } == [150, 0])
    }

    @Test func putsTheSongsNamesOnTheDisc() throws {
        let disc = try prepare(seconds: 8) { _ in 0.1 }
        let names = try DiscBurner.names(for: disc)
        #expect(names.object(forKey: DRCDTextTitleKey, ofTrack: 1) as? String == "Café 1")
        #expect(names.object(forKey: DRCDTextPerformerKey, ofTrack: 1) as? String == "Artist")
    }

    @Test func refusesToBurnUntilEverySongIsNamed() throws {
        let disc = try prepare(seconds: 12, markers: [5 * 48000], unnamed: [1]) { _ in 0.1 }
        #expect(throws: DiscError(description: "Name every song first")) { try DiscBurner.names(for: disc) }
    }

    @Test(arguments: [0, 667, -12]) func acceptsADiscReadSlightlyOff(offset: Int) throws {
        let disc = try prepare(seconds: 12, markers: [5 * 48000]) { $0 < 0.3 ? 0 : 0.5 * sin($0 * $0 * 900) }
        #expect(try DiscCheck.compare(disc, with: rip(disc, offset: offset)) == offset)
    }

    @Test func noticesDamageBesideAJoinAndMissingTracks() throws {
        let disc = try prepare(seconds: 12, markers: [5 * 48000]) { 0.5 * sin($0 * $0 * 900) }
        let damaged = try rip(disc, offset: 30) { $0[(5 * 44100 + 10) * 2] ^= 1 }
        #expect(throws: DiscError(description: "Track 2 differs from the prepared mix")) {
            try DiscCheck.compare(disc, with: damaged)
        }
        try FileManager.default.removeItem(at: damaged.appending(path: "2 Audio Track.aiff"))
        #expect(throws: DiscError(description: "The disc has 1 tracks, not 2")) {
            try DiscCheck.compare(disc, with: damaged)
        }
    }

    // MARK: Helpers

    private func prepare(seconds: Int, markers: [Int64] = [], unnamed: Set<Int> = [], sample: (Double) -> Double) throws
        -> PreparedDisc
    {
        let recording = folder.appending(path: "mix.caf")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2))
        let frames = seconds * 48000
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)))
        buffer.frameLength = AVAudioFrameCount(frames)
        let channels = try #require(buffer.floatChannelData)
        for frame in 0..<frames {
            let value = Float(sample(Double(frame) / 48000))
            channels[0][frame] = value
            channels[1][frame] = -value
        }
        let file = try AVAudioFile(forWriting: recording, settings: format.settings)
        try file.write(from: buffer)
        file.close()

        var mix = Mix(length: Int64(frames), sampleRate: 48000)
        for marker in markers { mix.addMarker(at: marker) }
        for index in mix.tracks.indices where !unnamed.contains(index) {
            mix.name(index, title: "Café \(index + 1)")
            mix.name(index, artist: "Artist")
        }
        try MixFile(recording: recording).save(mix)
        return try PreparedDisc(recording: recording, in: folder.appending(path: "disc"))
    }

    /// The disc as macOS would mount it, read `offset` frames late.
    private func rip(_ disc: PreparedDisc, offset: Int, damage: (inout [Int16]) -> Void = { _ in }) throws -> URL {
        let volume = folder.appending(path: "Audio CD")
        try FileManager.default.createDirectory(at: volume, withIntermediateDirectories: true)
        let silence = [Int16](repeating: 0, count: 2 * abs(offset))
        var samples = try disc.tracks.flatMap { try interleaved($0.url) }
        samples = offset >= 0 ? silence + samples : Array(samples.dropFirst(silence.count)) + silence
        damage(&samples)
        var start = 0
        for (index, track) in disc.tracks.enumerated() {
            let count = track.sectors * DiscLayout.framesPerSector
            try save(samples[start..<start + count * 2], to: volume.appending(path: "\(index + 1) Audio Track.aiff"))
            start += count * 2
        }
        return volume
    }

    /// As macOS shows a track on a mounted CD.
    private func save(_ samples: ArraySlice<Int16>, to url: URL) throws {
        var data = Data("FORM\0\0\0\0AIFC".utf8)
        data.append(Data(count: 2352 - data.count))
        for sample in samples { withUnsafeBytes(of: sample.littleEndian) { data.append(contentsOf: $0) } }
        try data.write(to: url)
    }

    private func interleaved(_ url: URL) throws -> [Int16] {
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatInt16, interleaved: true)
        #expect(file.fileFormat.sampleRate == 44100)
        let buffer = try #require(
            AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        let samples = try #require(buffer.int16ChannelData)[0]
        return Array(UnsafeBufferPointer(start: samples, count: Int(buffer.frameLength) * 2))
    }

    private func left(_ url: URL) throws -> [Int16] {
        let samples = try interleaved(url)
        return stride(from: 0, to: samples.count, by: 2).map { samples[$0] }
    }
}

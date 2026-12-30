import Foundation
import Testing

@testable import SideburnMix

@Suite final class MixFileTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var recording: URL { folder.appending(path: "take.caf") }
    private var file: MixFile { MixFile(recording: recording) }

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    @Test func aNewRecordingIsOneTrack() throws {
        #expect(try file.load(length: 6000, sampleRate: 100) == Mix(length: 6000, sampleRate: 100))
    }

    @Test func reopeningKeepsMarkersAndNamesWithoutTouchingTheRecording() throws {
        let audio = Data("untouched".utf8)
        try audio.write(to: recording)
        var mix = Mix(length: 6000, sampleRate: 100)
        mix.addMarker(at: mix.middle(of: 0))
        mix.moveMarker(of: 1, to: 2345)
        mix.name(1, title: "Headlights")
        mix.name(1, artist: "Nova Club")
        try file.save(mix)

        #expect(try file.load(length: 6000, sampleRate: 100) == mix)
        #expect(try Data(contentsOf: recording) == audio)
    }

    @Test(arguments: [
        ("not json", MixFile.Failure.unreadable),
        (#"{"version": 2, "songs": []}"#, .madeByNewerVersion),
        (#"{"version": 1, "tracks": []}"#, .doesNotFitRecording),
        (
            #"{"version": 1, "tracks": [{"start": 0, "title": "", "artist": ""}, {"start": 9000, "title": "", "artist": ""}]}"#,
            .doesNotFitRecording
        ),
    ])
    func refusesASavedMixItCannotTrust(contents: String, failure: MixFile.Failure) throws {
        try Data(contents.utf8).write(to: file.url)
        #expect(throws: failure) { try file.load(length: 6000, sampleRate: 100) }
    }
}

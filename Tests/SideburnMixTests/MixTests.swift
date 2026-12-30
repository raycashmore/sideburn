import Testing

@testable import SideburnMix

@Suite struct MixTests {
    /// 100 frames a second keeps the numbers readable: 60 seconds long, 4-second minimum tracks.
    private var mix = Mix(length: 6000, sampleRate: 100)

    @Test mutating func addingAMarkerMakesASecondTrackAndKeepsTheFirstName() {
        mix.name(0, title: "Satellite Town")
        mix.addMarker(at: 3000)
        #expect(mix.tracks.map(\.start) == [0, 3000])
        #expect(mix.tracks.map(\.title) == ["Satellite Town", ""])
        #expect(mix.lengthInSeconds(of: 0) == 30)
        #expect(mix.lengthInSeconds(of: 1) == 30)
    }

    @Test mutating func aMarkerStopsBeforeEitherTrackIsTooShortForACD() {
        mix.addMarker(at: 3000)
        mix.moveMarker(of: 1, to: -50)
        #expect(mix.tracks[1].start == 400)
        mix.moveMarker(of: 1, to: 9000)
        #expect(mix.tracks[1].start == 5600)
    }

    @Test mutating func aMarkerCannotPassTheNextOne() {
        mix.addMarker(at: 3000)
        mix.addMarker(at: 1500)
        mix.moveMarker(of: 1, to: 5000)
        #expect(mix.tracks.map(\.start) == [0, 2600, 3000])
    }

    @Test mutating func theFirstTrackAlwaysStartsAtTheBeginning() {
        mix.moveMarker(of: 0, to: 500)
        let removed = mix.removeMarker(of: 0)
        #expect(removed == nil)
        #expect(mix.tracks.map(\.start) == [0])
    }

    @Test mutating func aRemovedMarkerComesBackWithItsName() throws {
        mix.addMarker(at: 3000)
        mix.name(1, title: "Headlights")
        let before = mix
        let removed = mix.removeMarker(of: 1)
        #expect(mix.tracks.count == 1)
        mix.restore(try #require(removed), at: 1)
        #expect(mix == before)
    }

    @Test func aShortRecordingCannotBeSplit() {
        var short = Mix(length: 700, sampleRate: 100)
        #expect(!short.canAddMarker(at: 350))
        short.addMarker(at: 350)
        #expect(short.tracks.count == 1)
    }
}

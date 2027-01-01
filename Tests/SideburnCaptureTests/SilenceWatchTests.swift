import Testing

@testable import SideburnCapture

@Suite struct SilenceWatchTests {
    @Test func warnsOnceWhenPlaybackArrivesAsSilence() {
        var watch = SilenceWatch()
        let warnings = (1...12).map { _ in watch.observe(peak: 0, seconds: 1, isSomethingPlaying: true) }
        #expect(warnings.filter { $0 }.count == 1)
        #expect(warnings.firstIndex(of: true) == 4)
    }

    @Test func staysQuietWhenNothingIsPlaying() {
        var watch = SilenceWatch()
        #expect((1...12).allSatisfy { _ in !watch.observe(peak: 0, seconds: 1, isSomethingPlaying: false) })
    }

    @Test func veryQuietMusicIsNotSilence() {
        var watch = SilenceWatch()
        #expect((1...12).allSatisfy { _ in !watch.observe(peak: 0.00001, seconds: 1, isSomethingPlaying: true) })
    }

    @Test func warnsAgainAfterSoundReturnsAndStops() {
        var watch = SilenceWatch()
        for _ in 1...6 { _ = watch.observe(peak: 0, seconds: 1, isSomethingPlaying: true) }
        _ = watch.observe(peak: 0.5, seconds: 1, isSomethingPlaying: true)
        let warnings = (1...6).map { _ in watch.observe(peak: 0, seconds: 1, isSomethingPlaying: true) }
        #expect(warnings.contains(true))
    }

    @Test func saysWhyNothingIsBeingRecorded() {
        var watch = SilenceWatch()
        for _ in 1...4 { _ = watch.observe(peak: 0, seconds: 1, isSomethingPlaying: false) }
        #expect(watch.silence == nil)
        _ = watch.observe(peak: 0, seconds: 1, isSomethingPlaying: false)
        #expect(watch.silence == .nothingPlaying)
        for _ in 1...5 { _ = watch.observe(peak: 0, seconds: 1, isSomethingPlaying: true) }
        #expect(watch.silence == .blocked)
        _ = watch.observe(peak: 0.1, seconds: 1, isSomethingPlaying: true)
        #expect(watch.silence == nil)
    }
}

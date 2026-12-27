import Testing

@testable import SideburnCapture

@Suite struct StereoRingTests {
    private func read(_ ring: StereoRing) -> [Float] {
        var result: [Float] = []
        ring.drain { result.append(contentsOf: $0) }
        return result
    }

    @Test func keepsSamplesInOrderAcrossTheWrap() {
        let ring = StereoRing(capacity: 4)
        #expect(ring.write([1, -1, 2, -2, 3, -3], frames: 3))
        #expect(read(ring) == [1, -1, 2, -2, 3, -3])
        #expect(ring.write([4, -4, 5, -5, 6, -6], frames: 3))
        #expect(read(ring) == [4, -4, 5, -5, 6, -6])
        #expect(read(ring).isEmpty)
    }

    @Test func refusesAudioThatWouldOverwriteUnsavedSamples() {
        let ring = StereoRing(capacity: 2)
        #expect(ring.write([1, 1, 2, 2], frames: 2))
        #expect(!ring.write([3, 3], frames: 1))
        #expect(read(ring) == [1, 1, 2, 2])
        #expect(ring.write([3, 3], frames: 1))
    }
}

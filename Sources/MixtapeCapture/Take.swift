import CoreAudio
import Foundation
import Synchronization

/// The audio side of a recording: buffers what arrives, saves it and measures it.
///
/// `receive` runs on Core Audio's real-time thread and only touches the ring,
/// `expectedSampleTime` and `droppedFrames`. Everything else is confined to `queue`.
final class Take: @unchecked Sendable {
    private let queue = DispatchQueue(label: "mixtape.writer", qos: .userInitiated)
    /// About ten seconds, enough to ride out a slow disk.
    private let ring = StereoRing(capacity: 1 << 19)
    private let droppedFrames = Atomic<Int>(0)
    private var expectedSampleTime: Double?

    private let master: MasterFile
    private let report: @Sendable (String) -> Void
    private let onFailure: @Sendable (Error) -> Void
    private var timer: DispatchSourceTimer?
    private var reportedDrops = 0
    private var peak: Float = 0
    private var recentPeak: Float = 0

    init(
        master: MasterFile,
        report: @escaping @Sendable (String) -> Void,
        onFailure: @escaping @Sendable (Error) -> Void
    ) {
        self.master = master
        self.report = report
        self.onFailure = onFailure

        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 0.1)
        timer.setEventHandler { [weak self] in self?.saveOrFail() }
        timer.resume()
        self.timer = timer
    }

    /// Call only while no tap is delivering audio.
    func beginStream(_ format: AudioStreamBasicDescription) throws {
        try queue.sync {
            try save()
            expectedSampleTime = nil
            try master.accept(format)
        }
    }

    /// Real-time thread: no locks, allocation or file access.
    func receive(_ input: UnsafePointer<AudioBufferList>, at time: AudioTimeStamp) {
        let buffer = input.pointee.mBuffers
        guard let data = buffer.mData else { return }
        let frames = Int(buffer.mDataByteSize) / (MemoryLayout<Float>.size * StereoRing.channels)

        var missing = 0
        if let expectedSampleTime, time.mSampleTime > expectedSampleTime {
            missing = Int(time.mSampleTime - expectedSampleTime)
        }
        expectedSampleTime = time.mSampleTime + Double(frames)

        if !ring.write(data.assumingMemoryBound(to: Float.self), frames: frames) { missing += frames }
        if missing > 0 { droppedFrames.add(missing, ordering: .relaxed) }
    }

    func takeRecentPeak() -> Float {
        queue.sync {
            defer { recentPeak = 0 }
            return recentPeak
        }
    }

    func finish(interruptions: Int) throws -> RecordingSummary {
        try queue.sync {
            timer?.cancel()
            let saved = Result { try save() }
            try master.close()
            try saved.get()
            return RecordingSummary(
                seconds: Double(master.framesWritten) / master.sampleRate,
                sampleRate: master.sampleRate,
                peak: peak,
                droppedFrames: reportedDrops,
                interruptions: interruptions)
        }
    }

    private func saveOrFail() {
        do {
            try save()
        } catch {
            timer?.cancel()
            onFailure(error)
        }
    }

    private func save() throws {
        try ring.drain { samples in
            for sample in samples { recentPeak = max(recentPeak, abs(sample)) }
            peak = max(peak, recentPeak)
            try master.write(samples)
        }
        let dropped = droppedFrames.load(ordering: .relaxed)
        if dropped > reportedDrops {
            let position = Double(master.framesWritten) / master.sampleRate
            report(String(format: "GAP: %d frames lost just before %.1f s", dropped - reportedDrops, position))
            reportedDrops = dropped
        }
    }
}

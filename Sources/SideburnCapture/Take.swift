import CoreAudio
import Foundation
import Synchronization

/// The audio side of a recording: buffers what arrives, saves it and measures it.
///
/// `receive` runs on Core Audio's real-time thread and only touches the ring,
/// `expectedSampleTime` and `droppedFrames`. Everything else is confined to `queue`.
final class Take: @unchecked Sendable {
    private let queue = DispatchQueue(label: "sideburn.writer", qos: .userInitiated)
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
    private var levels = (left: Float(0), right: Float(0))

    init(
        master: MasterFile,
        report: @escaping @Sendable (String) -> Void,
        onFailure: @escaping @Sendable (Error) -> Void
    ) {
        self.master = master
        self.report = report
        self.onFailure = onFailure

        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 0.05)
        timer.setEventHandler { [weak self] in self?.saveOrFail() }
        timer.resume()
        self.timer = timer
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

    func secondsSaved() -> Double {
        queue.sync { Double(master.framesWritten) / master.sampleRate }
    }

    /// How much is saved, and the levels since the last call.
    func takeStatus(silence: RecordingStatus.Silence?) -> RecordingStatus {
        queue.sync {
            defer { levels = (0, 0) }
            return RecordingStatus(
                frames: master.framesWritten, sampleRate: master.sampleRate, left: levels.left, right: levels.right,
                silence: levels.left > 0 || levels.right > 0 ? nil : silence)
        }
    }

    /// The loudest sample since the last call.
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
            var left: Float = 0
            var right: Float = 0
            for index in stride(from: 0, to: samples.count, by: StereoRing.channels) {
                left = max(left, abs(samples[index]))
                right = max(right, abs(samples[index + 1]))
            }
            levels = (max(levels.left, left), max(levels.right, right))
            recentPeak = max(recentPeak, left, right)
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

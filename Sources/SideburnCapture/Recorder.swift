import CoreAudio
import Foundation

public struct RecordingSummary: Sendable {
    public let seconds: Double
    public let sampleRate: Double
    public let peak: Float
    public let droppedFrames: Int
    public let interruptions: Int

    public init(seconds: Double, sampleRate: Double, peak: Float, droppedFrames: Int, interruptions: Int) {
        self.seconds = seconds
        self.sampleRate = sampleRate
        self.peak = peak
        self.droppedFrames = droppedFrames
        self.interruptions = interruptions
    }
}

/// What a recording is doing now.
public struct RecordingStatus: Sendable {
    public enum Silence: Sendable { case nothingPlaying, blocked }

    public let frames: Int64
    public let sampleRate: Double
    /// The loudest sample on each side since the last status.
    public let left: Float
    public let right: Float
    /// Set after five seconds of silence.
    public let silence: Silence?

    public init(frames: Int64, sampleRate: Double, left: Float, right: Float, silence: Silence?) {
        self.frames = frames
        self.sampleRate = sampleRate
        self.left = left
        self.right = right
        self.silence = silence
    }
}

/// Records the Mac's output to one master file until stopped.
///
/// The tap keeps running when the output device or its sample rate changes, but
/// the app playing music usually pauses briefly, so those moments are reported.
///
/// All state is confined to `queue`.
public final class Recorder: @unchecked Sendable {
    private let queue = DispatchQueue(label: "sideburn.recorder")
    private let url: URL
    private let report: @Sendable (String) -> Void
    private let onFailure: @Sendable (Error) -> Void

    private var take: Take?
    private var tap: SystemAudioTap?
    private var formatListener: PropertyListener?
    private var outputListener: PropertyListener?
    private var outputRateListener: PropertyListener?
    private var outputRate: Double = 0
    private var timer: DispatchSourceTimer?
    private var interruptions = 0
    private var silence = SilenceWatch()
    /// Keeps the Mac awake, and keeps macOS from slowing the app down behind other windows.
    private var activity: NSObjectProtocol?

    public init(
        url: URL,
        report: @escaping @Sendable (String) -> Void,
        onFailure: @escaping @Sendable (Error) -> Void
    ) {
        self.url = url
        self.report = report
        self.onFailure = onFailure
    }

    public func start() throws {
        try queue.sync {
            let tap = try SystemAudioTap()
            let take = try Take(
                master: MasterFile(url: url, sampleRate: tap.format.mSampleRate),
                report: report, onFailure: onFailure)
            self.tap = tap
            self.take = take
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Recording")
            do {
                try tap.start { take.receive($0, at: $1) }
                try watchForInterruptions(to: tap)
                startSilenceChecks()
                report("Listening to \(try AudioSystem.outputDevice().name) at \(Int(tap.format.mSampleRate)) Hz")
            } catch {
                // Nothing worth keeping was recorded, so don't leave an empty file behind.
                _ = try? finish()
                try? FileManager.default.removeItem(at: url)
                throw error
            }
        }
    }

    public func stop() throws -> RecordingSummary {
        try queue.sync { try finish() }
    }

    private func finish() throws -> RecordingSummary {
        timer?.cancel()
        formatListener = nil
        outputListener = nil
        outputRateListener = nil
        tap?.stop()
        tap = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        guard let take else { throw CaptureError(description: "Nothing was being recorded") }
        self.take = nil
        return try take.finish(interruptions: interruptions)
    }

    /// Nil when nothing is being recorded.
    public func status() async -> RecordingStatus? {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                continuation.resume(returning: take?.takeStatus(silence: silence.silence))
            }
        }
    }

    private func watchForInterruptions(to tap: SystemAudioTap) throws {
        outputListener = try PropertyListener(
            object: .system, selector: kAudioHardwarePropertyDefaultOutputDevice, queue: queue
        ) { [weak self] in self?.outputDeviceChanged() }
        try watchOutputRate()

        let onFailure = onFailure
        formatListener = try PropertyListener(
            object: tap.tapID, selector: kAudioTapPropertyFormat, queue: queue
        ) {
            onFailure(CaptureError(description: "The Mac's audio format changed"))
        }
    }

    private func watchOutputRate() throws {
        let device = try AudioSystem.outputDevice().id
        outputRate = try AudioSystem.sampleRate(of: device)
        outputRateListener = try PropertyListener(
            object: device, selector: kAudioDevicePropertyNominalSampleRate, queue: queue
        ) { [weak self] in self?.outputRateNotified(for: device) }
    }

    /// macOS can notify more than once for a single change.
    private func outputRateNotified(for device: AudioObjectID) {
        guard let rate = try? AudioSystem.sampleRate(of: device), rate != outputRate else { return }
        outputRate = rate
        interrupted(by: "output sample rate changed to \(Int(rate)) Hz")
    }

    private func outputDeviceChanged() {
        do {
            interrupted(by: "output moved to \(try AudioSystem.outputDevice().name)")
            try watchOutputRate()
        } catch {
            report("WARNING: \(error)")
        }
    }

    private func interrupted(by cause: String) {
        guard let take else { return }
        interruptions += 1
        report(String(format: "INTERRUPTED near %.1f s: ", take.secondsSaved()) + cause + ". Check for a short silence")
    }

    private func startSilenceChecks() {
        let interval = 1.0
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + interval, repeating: interval)
        timer.setEventHandler { [weak self] in
            guard let self, let take else { return }
            let apps = AudioSystem.appsPlayingAudio()
            let needsWarning = silence.observe(
                peak: take.takeRecentPeak(), seconds: interval, isSomethingPlaying: !apps.isEmpty)
            if needsWarning {
                report(
                    "WARNING: only silence is arriving. If you can hear music, it is not being recorded."
                        + " Audio is open in: " + apps.joined(separator: ", ")
                        + ". Check that Sideburn Recorder may record system audio in System Settings >"
                        + " Privacy & Security. If other apps record, this one blocks recording")
            }
        }
        timer.resume()
        self.timer = timer
    }
}

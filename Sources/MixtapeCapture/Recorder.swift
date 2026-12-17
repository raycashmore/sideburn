import CoreAudio
import Foundation

public struct RecordingSummary: Sendable {
    public let seconds: Double
    public let sampleRate: Double
    public let peak: Float
    public let droppedFrames: Int
    public let interruptions: Int
}

/// Records the Mac's output to one master file until stopped, reconnecting when
/// the output device or its sample rate changes.
///
/// All state is confined to `queue`.
public final class Recorder: @unchecked Sendable {
    private let queue = DispatchQueue(label: "mixtape.recorder")
    private let url: URL
    private let report: @Sendable (String) -> Void
    private let onFailure: @Sendable (Error) -> Void

    private var take: Take?
    private var tap: SystemAudioTap?
    private var formatListener: PropertyListener?
    private var outputListener: PropertyListener?
    private var timer: DispatchSourceTimer?
    private var interruptions = 0
    private var silence = SilenceWatch()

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
            try connect()
            outputListener = try PropertyListener(
                object: .system, selector: kAudioHardwarePropertyDefaultOutputDevice, queue: queue
            ) { [weak self] in self?.reconnect(because: "Output device changed") }
            startSilenceChecks()
        }
    }

    public func stop() throws -> RecordingSummary {
        try queue.sync {
            timer?.cancel()
            outputListener = nil
            disconnect()
            guard let take else { throw CaptureError(description: "Nothing was being recorded") }
            self.take = nil
            return try take.finish(interruptions: interruptions)
        }
    }

    private func connect() throws {
        let tap = try SystemAudioTap()
        let take = try self.take ?? Take(
            master: MasterFile(url: url, sampleRate: tap.format.mSampleRate),
            report: report, onFailure: onFailure)
        self.take = take
        try take.beginStream(tap.format)
        try tap.start { take.receive($0, at: $1) }
        self.tap = tap
        formatListener = try PropertyListener(
            object: tap.tapID, selector: kAudioTapPropertyFormat, queue: queue
        ) { [weak self] in self?.reconnect(because: "Audio format changed") }
        report("Listening to \(try AudioSystem.defaultOutputName()) at \(Int(tap.format.mSampleRate)) Hz")
    }

    private func disconnect() {
        formatListener = nil
        tap?.stop()
        tap = nil
    }

    private func reconnect(because reason: String) {
        guard take != nil else { return }
        let start = Date()
        interruptions += 1
        disconnect()
        do {
            try connect()
            let milliseconds = Int(Date().timeIntervalSince(start) * 1000)
            report("INTERRUPTED: \(reason). Recording resumed after about \(milliseconds) ms")
        } catch {
            onFailure(error)
        }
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
                    "WARNING: only silence is arriving while these are playing: "
                        + apps.joined(separator: ", ")
                        + ". Check System Audio Recording permission for Mixtape Recorder in System Settings."
                        + " If other apps record fine, this source cannot be recorded")
            }
        }
        timer.resume()
        self.timer = timer
    }
}

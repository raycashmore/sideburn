import Foundation
import Observation
import SideburnCapture
import SideburnMix

/// What the deck needs from `Recorder`, so tests can record without any sound.
protocol MixRecorder: Sendable {
    func start() throws
    func status() async -> RecordingStatus?
    func stop() throws -> RecordingSummary
}

extension Recorder: MixRecorder {}

/// A mix being recorded: how long it is, how loud it is and where its tracks start.
@MainActor @Observable
final class LiveRecording {
    typealias MakeRecorder = (URL, @escaping @Sendable (Error) -> Void) -> any MixRecorder

    /// What an 80-minute blank CD-R really holds.
    private static let discSeconds = 79.0 * 60 + 57
    private static let silent = -100.0
    private static let secondsBetweenUpdates = 0.05
    private static let fallPerSecond = 30.0

    let url: URL
    private(set) var mix = Mix(length: 0, sampleRate: 48000)
    /// In decibels below full scale. They rise at once and fall slowly, so they can be read.
    private(set) var left = silent
    private(set) var right = silent
    private(set) var silence: RecordingStatus.Silence?
    /// False until macOS has let Sideburn record, which can wait for an answer from you.
    private(set) var isRunning = false

    var secondsIntoTrack: Double { mix.lengthInSeconds(of: mix.tracks.count - 1) }
    var secondsLeftOnDisc: Double { Self.discSeconds - mix.seconds(mix.length) }

    @ObservationIgnored private let recorder: any MixRecorder
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var savedTracks = 1

    /// `onFailure` is called if recording can't carry on. What was recorded until then is kept.
    init(
        in folder: URL, makeRecorder: MakeRecorder, onFailure: @escaping @MainActor @Sendable (Error) -> Void
    ) {
        let name = Date.now.formatted(
            Date.VerbatimFormatStyle(
                format: """
                    \(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)-\
                    \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\
                    \(minute: .twoDigits)\(second: .twoDigits)
                    """, timeZone: .current, calendar: Calendar(identifier: .gregorian)))
        url = folder.appending(path: "\(name).caf")
        recorder = makeRecorder(url) { error in
            Task { @MainActor in onFailure(error) }
        }
    }

    func start() async throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try await Task.detached { [recorder] in try recorder.start() }.value
        isRunning = true
        updates = Task { [weak self] in
            while !Task.isCancelled, let status = await self?.recorder.status() {
                self?.update(status)
                try? await Task.sleep(for: .seconds(Self.secondsBetweenUpdates))
            }
        }
    }

    private func update(_ status: RecordingStatus) {
        if mix.length == 0 { mix = Mix(length: 0, sampleRate: status.sampleRate) }
        mix.grow(to: status.frames)
        left = level(after: left, peak: status.left)
        right = level(after: right, peak: status.right)
        silence = status.silence
        // A marker is saved once its track is long enough to keep, in case the app doesn't get to finish.
        // If that fails, stopping tries again and says so.
        try? saveMarkers()
    }

    private func level(after level: Double, peak: Float) -> Double {
        max(Double(20 * log10(peak)), level - Self.fallPerSecond * Self.secondsBetweenUpdates, Self.silent)
    }

    func addMarker() { mix.startTrack() }

    /// Returns anything you should know about the recording.
    func stop(after failure: Error?) async -> MixSession.Problem? {
        updates?.cancel()
        let result = await Task.detached { [recorder] in Result { try recorder.stop() } }.value
        let markers = Result { try saveMarkers() }
        do {
            if let failure { throw failure }
            let summary = try result.get()
            if case .failure(let error) = markers {
                return MixSession.Problem(headline: "MARKERS LOST", detail: error.localizedDescription)
            }
            return Self.problem(with: summary)
        } catch {
            return MixSession.Problem(headline: "STOPPED EARLY", detail: error.localizedDescription)
        }
    }

    private static func problem(with summary: RecordingSummary) -> MixSession.Problem? {
        if summary.droppedFrames > 0 {
            let seconds = Double(summary.droppedFrames) / summary.sampleRate
            return MixSession.Problem(
                headline: "SOUND LOST", detail: String(format: "%.2f seconds are missing", seconds))
        }
        if summary.interruptions > 0 {
            return MixSession.Problem(
                headline: "CHECK FOR GAPS", detail: "The sound output changed while recording")
        }
        return nil
    }

    /// For quitting, when there is no time to wait.
    func finishNow() {
        guard isRunning else { return }
        updates?.cancel()
        _ = try? recorder.stop()
        try? saveMarkers()
    }

    private func saveMarkers() throws {
        let mix = mix.stoppedHere
        guard mix.tracks.count > savedTracks else { return }
        try MixFile(recording: url).save(mix)
        savedTracks = mix.tracks.count
    }
}

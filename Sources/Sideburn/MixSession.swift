import AppKit
import Observation
import SideburnCapture
import SideburnMix
import UniformTypeIdentifiers

/// The recording on the deck, and every change made to its markers and names.
@MainActor @Observable
final class MixSession {
    enum Step { case record, mark, name }

    struct Problem: Equatable {
        let headline: String
        let detail: String
    }

    struct OpenMix {
        let name: String
        let file: MixFile
        let waveform: Waveform
        let player: Player
        var mix: Mix
    }

    private(set) var open: OpenMix?
    /// The mix being recorded. The one that was open stays until this one is ready to mark.
    private(set) var live: LiveRecording?
    /// The open mix, except on REC. That is always a blank deck, because Record starts a new recording.
    var shown: OpenMix? { step == .record ? nil : open }
    private(set) var isReading = false
    /// An unsaved change matters more than anything else the display could say.
    var problem: Problem? { saveFailure ?? notice }
    private var saveFailure: Problem?
    private var notice: Problem?
    private(set) var step = Step.record
    /// The track the playhead is in.
    var selected: Int { open.map { $0.mix.index(at: $0.player.playhead) } ?? 0 }
    /// How far the playhead is into its track. It starts again at each marker, as on a CD player.
    var secondsIntoTrack: Double {
        open.map { $0.mix.seconds($0.player.playhead - $0.mix.tracks[selected].start) } ?? 0
    }
    @ObservationIgnored var undoManager: UndoManager?
    /// The marker the deck is asking about.
    private(set) var markerToRemove: Int?
    /// The marker being moved, and where it was.
    @ObservationIgnored private var move: (index: Int, start: Int64)?

    /// Recording can fail before it has finished starting.
    @ObservationIgnored private var failureWhileStarting: Error?
    @ObservationIgnored private let recordings: URL
    @ObservationIgnored private let makeRecorder: LiveRecording.MakeRecorder

    init(
        recordings: URL = MixSession.recordingsFolder,
        makeRecorder: @escaping LiveRecording.MakeRecorder = { Recorder(url: $0, report: { _ in }, onFailure: $1) }
    ) {
        self.recordings = recordings
        self.makeRecorder = makeRecorder
    }

    // MARK: Recording

    func record() {
        guard live == nil, !isReading, step == .record, saveUnsavedChange() else { return }
        open?.player.stop()
        notice = nil
        let live = LiveRecording(in: recordings, makeRecorder: makeRecorder) { [weak self] in
            self?.stopRecording(after: $0)
        }
        self.live = live
        failureWhileStarting = nil
        Task {
            do {
                try await live.start()
                if let failureWhileStarting { stopRecording(after: failureWhileStarting) }
            } catch {
                self.live = nil
                notice = Problem(headline: "CAN'T RECORD", detail: error.localizedDescription)
            }
        }
    }

    /// Saves the recording and opens it for marking.
    func stopRecording() { stopRecording(after: nil) }

    private func stopRecording(after failure: Error?) {
        guard let live, !isReading else { return }
        guard live.isRunning else {
            failureWhileStarting = failure
            return
        }
        isReading = true
        Task {
            let problem = await live.stop(after: failure)
            self.live = nil
            await read(live.url)
            if notice == nil { notice = problem }
        }
    }

    /// Quitting keeps what has been recorded.
    func finishBeforeQuitting() { live?.finishNow() }

    // MARK: Opening

    func chooseRecording() {
        guard live == nil else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType("com.apple.coreaudio-format")].compactMap { $0 }
        panel.prompt = "Open"
        if FileManager.default.fileExists(atPath: recordings.path) {
            panel.directoryURL = recordings
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        openRecording(at: url)
    }

    /// Where `scripts/record.sh` saves, seen from `build/Sideburn.app`.
    static let recordingsFolder = Bundle.main.bundleURL
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "recordings")

    func openRecording(at url: URL) {
        guard !isReading, live == nil else { return }
        endMove()
        open?.player.stop()
        guard saveUnsavedChange() else { return }
        isReading = true
        notice = nil
        Task { await read(url) }
    }

    /// Tries again if the last change couldn't be saved. Returns false if it still can't.
    private func saveUnsavedChange() -> Bool {
        if saveFailure != nil { save() }
        return saveFailure == nil
    }

    private func read(_ url: URL) async {
        defer {
            isReading = false
            markerToRemove = nil
        }
        do {
            let waveform = try await Task.detached { try Waveform(recording: url) }.value
            let file = MixFile(recording: url)
            let mix = try file.load(length: waveform.length, sampleRate: waveform.sampleRate)
            open = OpenMix(
                name: url.deletingPathExtension().lastPathComponent, file: file, waveform: waveform,
                player: try Player(recording: url), mix: mix)
            move = nil
            undoManager?.removeAllActions(withTarget: self)
            step = .mark
        } catch {
            notice = Problem(headline: "CAN'T OPEN", detail: Self.explain(error, opening: url))
        }
    }

    private static func explain(_ error: Error, opening url: URL) -> String {
        if error is Waveform.Failure { return "\(url.lastPathComponent) is empty." }
        let saved = MixFile(recording: url).url.lastPathComponent
        return switch error as? MixFile.Failure {
        case .unreadable: "\(saved) is damaged."
        case .madeByNewerVersion: "\(saved) needs a newer Sideburn."
        case .doesNotFitRecording: "\(saved) belongs to another recording."
        case nil: "\(url.lastPathComponent) can't be read."
        }
    }

    // MARK: Moving around

    func show(_ step: Step) {
        guard step != self.step, live == nil else { return }
        endMove()
        open?.player.stop()
        notice = nil
        // Undo must not move markers that are out of sight.
        if self.step == .mark { undoManager?.removeAllActions(withTarget: self) }
        self.step = step
    }

    /// Goes to the start of a track.
    func select(_ index: Int) {
        guard let open, open.mix.tracks.indices.contains(index),
            open.player.playhead != open.mix.tracks[index].start
        else { return }
        movePlayhead(to: open.mix.tracks[index].start)
    }

    /// The mix plays on from the new point.
    func movePlayhead(to frame: Int64) {
        guard let open else { return }
        open.player.movePlayhead(to: min(max(0, frame), open.mix.length - 1))
    }

    /// A second press goes back another track, as on a CD player.
    func previous() {
        go(to: max(0, step == .name || secondsIntoTrack < 2 ? selected - 1 : selected))
    }

    func next() { go(to: selected + 1) }

    private func go(to index: Int) {
        guard let open, open.mix.tracks.indices.contains(index) else { return }
        let wasPlayingTrack = open.player.playing == .track
        if wasPlayingTrack { stop() }
        select(index)
        if wasPlayingTrack { play() }
    }

    // MARK: Markers

    /// While the mix plays a marker can only go where you are, so the key stays ready for the next song.
    var canAddMarker: Bool { open?.player.playing == .mix || nextMarker != nil }

    /// At the playhead. If that is too close to another marker, in the middle of the track.
    private var nextMarker: Int64? {
        guard let open else { return nil }
        let isPlaying = open.player.playing == .mix
        let candidates = [open.player.playhead] + (isPlaying ? [] : [open.mix.middle(of: selected)])
        return candidates.first { open.mix.canAddMarker(at: $0) }
    }

    /// The mix plays on, so markers can go in as the songs change.
    func addMarker() {
        cancelPending()
        guard let open, let frame = nextMarker else { return }
        let index = selected + 1
        editMarkers { $0.addMarker(at: frame) }
        if open.player.playing != .mix { movePlayhead(to: frame) }
        registerUndo("Add Marker") { $0.removeMarker(of: index) }
    }

    /// Asks about the marker that starts the track you are in. Stops the mix, so you stay in that track.
    func askToRemoveMarker() {
        guard move == nil else { return }
        stop()
        guard selected > 0 else { return }
        markerToRemove = selected
    }

    /// Joins the track onto the one before it.
    func confirmRemoval() {
        guard let index = markerToRemove else { return }
        removeMarker(of: index)
    }

    func cancelRemoval() { markerToRemove = nil }

    private func removeMarker(of index: Int) {
        var removed: Track?
        editMarkers { removed = $0.removeMarker(of: index) }
        guard let removed else { return }
        if open?.player.playing != .mix { movePlayhead(to: removed.start) }
        registerUndo("Remove Marker") { $0.restore(removed, at: index) }
    }

    private func restore(_ track: Track, at index: Int) {
        editMarkers { $0.restore(track, at: index) }
        if open?.player.playing != .mix { movePlayhead(to: track.start) }
        registerUndo("Add Marker") { $0.removeMarker(of: index) }
    }

    func nudgeMarker(_ index: Int, bySeconds seconds: Double) {
        guard let mix = open?.mix else { return }
        beginMove(of: index)
        moveMarker(to: mix.tracks[index].start + Int64(seconds * mix.sampleRate))
        endMove()
    }

    func beginMove(of index: Int) {
        cancelPending()
        guard let tracks = open?.mix.tracks, tracks.indices.contains(index) else { return }
        move = (index, tracks[index].start)
    }

    /// Any change to the markers can renumber them, so a half-finished move or question is dropped.
    private func cancelPending() {
        markerToRemove = nil
        guard let (index, start) = move else { return }
        move = nil
        open?.mix.moveMarker(of: index, to: start)
    }

    /// Follows a drag, and takes the playhead along. Nothing is saved until `endMove`.
    /// Any other change to the markers cancels the move, so a drag can't carry on with the wrong one.
    func moveMarker(to frame: Int64) {
        guard let move, var mix = open?.mix else { return }
        mix.moveMarker(of: move.index, to: frame)
        open?.mix = mix
        stop()
        movePlayhead(to: mix.tracks[move.index].start)
    }

    func endMove() {
        guard let (index, start) = move else { return }
        move = nil
        guard open?.mix.tracks[index].start != start else { return }
        save()
        registerUndo("Move Marker") { session in
            session.beginMove(of: index)
            session.moveMarker(to: start)
            session.endMove()
        }
    }

    private func registerUndo(_ name: String, _ action: @escaping @MainActor (MixSession) -> Void) {
        guard let undoManager else { return }
        undoManager.registerUndo(withTarget: self) { session in
            MainActor.assumeIsolated { action(session) }
        }
        // Undo and redo carry the original name across by themselves.
        if !undoManager.isUndoing && !undoManager.isRedoing { undoManager.setActionName(name) }
    }

    // MARK: Names

    func name(_ index: Int, title: String) {
        edit { $0.name(index, title: title) }
    }

    func name(_ index: Int, artist: String) {
        edit { $0.name(index, artist: artist) }
    }

    // MARK: Listening

    /// While marking, plays on from the playhead. While naming, plays the song you are naming.
    func play() {
        guard let open, open.player.playing == nil else { return }
        guard !Self.isRecording else {
            notice = Problem(headline: "RECORDING", detail: "Stop recording to listen.")
            return
        }
        notice = nil
        switch step {
        case .record: break
        case .mark: open.player.playMix { !Self.isRecording }
        case .name:
            let start = open.mix.seconds(open.mix.tracks[selected].start)
            open.player.playTrack(from: start, to: start + open.mix.lengthInSeconds(of: selected)) {
                !Self.isRecording
            }
        }
    }

    func stop() { open?.player.stop() }

    /// The recorder would pick up anything Sideburn plays.
    private static var isRecording: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: "me.raycashmore.sideburn.recorder").isEmpty
    }

    // MARK: Saving

    private func editMarkers(_ change: (inout Mix) -> Void) {
        cancelPending()
        edit(change)
    }

    private func edit(_ change: (inout Mix) -> Void) {
        guard var mix = open?.mix else { return }
        change(&mix)
        guard mix != open?.mix else { return }
        open?.mix = mix
        save()
    }

    private func save() {
        guard let open else { return }
        do {
            try open.file.save(open.mix)
            saveFailure = nil
        } catch {
            saveFailure = Problem(headline: "NOT SAVED", detail: error.localizedDescription)
        }
    }
}

import AppKit
import Observation
import SideburnMix
import UniformTypeIdentifiers

/// The recording on the deck, and every change made to its markers and names.
@MainActor @Observable
final class MixSession {
    enum Step { case mark, name }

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
    private(set) var isReading = false
    /// An unsaved change matters more than anything else the display could say.
    var problem: Problem? { saveFailure ?? notice }
    private var saveFailure: Problem?
    private var notice: Problem?
    private(set) var step = Step.mark
    /// The track the playhead is in.
    var selected: Int { open.map { $0.mix.index(at: $0.player.playhead) } ?? 0 }
    /// The track whose start the playhead rests on. The first track has no marker.
    var selectedMarker: Int? {
        guard let open, selected > 0, open.player.playing != .mix,
            open.player.playhead == open.mix.tracks[selected].start
        else { return nil }
        return selected
    }
    @ObservationIgnored var undoManager: UndoManager?
    @ObservationIgnored private var startBeforeMove: Int64?

    // MARK: Opening

    func chooseRecording() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType("com.apple.coreaudio-format")].compactMap { $0 }
        panel.prompt = "Open"
        if FileManager.default.fileExists(atPath: Self.recordingsFolder.path) {
            panel.directoryURL = Self.recordingsFolder
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        openRecording(at: url)
    }

    /// Where `scripts/record.sh` saves, seen from `build/Sideburn.app`.
    private static let recordingsFolder = Bundle.main.bundleURL
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "recordings")

    func openRecording(at url: URL) {
        guard !isReading else { return }
        endMove()
        open?.player.stop()
        if saveFailure != nil {
            save()
            guard saveFailure == nil else { return }
        }
        isReading = true
        notice = nil
        Task {
            defer { isReading = false }
            do {
                let waveform = try await Task.detached { try Waveform(recording: url) }.value
                let file = MixFile(recording: url)
                let mix = try file.load(length: waveform.length, sampleRate: waveform.sampleRate)
                open = OpenMix(
                    name: url.deletingPathExtension().lastPathComponent, file: file, waveform: waveform,
                    player: try Player(recording: url), mix: mix)
                startBeforeMove = nil
                undoManager?.removeAllActions(withTarget: self)
                step = .mark
            } catch {
                open = nil
                notice = Problem(headline: "CAN'T OPEN", detail: Self.explain(error, opening: url))
            }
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
        guard step != self.step else { return }
        open?.player.stop()
        // Undo while naming must not move markers that are out of sight.
        if step == .name { undoManager?.removeAllActions(withTarget: self) }
        self.step = step
    }

    /// Goes to the start of a track.
    func select(_ index: Int) {
        guard let open, open.player.playhead != open.mix.tracks[index].start else { return }
        rest(at: open.mix.tracks[index].start)
    }

    func movePlayhead(to frame: Int64) {
        guard let open else { return }
        open.player.movePlayhead(to: min(max(0, frame), open.mix.length - 1))
    }

    private func rest(at frame: Int64) {
        open?.player.stop()
        open?.player.movePlayhead(to: frame)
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
        guard let open, let frame = nextMarker else { return }
        let index = selected + 1
        edit { $0.addMarker(at: frame) }
        if open.player.playing != .mix { rest(at: frame) }
        registerUndo("Add Marker") { $0.removeMarker(of: index) }
    }

    func removeSelectedMarker() {
        guard let selectedMarker else { return }
        removeMarker(of: selectedMarker)
    }

    private func removeMarker(of index: Int) {
        var removed: Track?
        editMarkers { removed = $0.removeMarker(of: index) }
        guard let removed else { return }
        rest(at: removed.start)
        registerUndo("Remove Marker") { $0.restore(removed, at: index) }
    }

    private func restore(_ track: Track, at index: Int) {
        editMarkers { $0.restore(track, at: index) }
        rest(at: track.start)
        registerUndo("Add Marker") { $0.removeMarker(of: index) }
    }

    func nudgeMarker(bySeconds seconds: Double) {
        guard let mix = open?.mix, let selectedMarker else { return }
        moveMarker(of: selectedMarker, to: mix.tracks[selectedMarker].start + Int64(seconds * mix.sampleRate))
        endMove()
    }

    /// Follows a drag. Nothing is saved until `endMove`. A drag loses its marker if undo takes it away.
    func moveMarker(of index: Int, to frame: Int64) {
        guard index == selectedMarker, var mix = open?.mix else { return }
        if startBeforeMove == nil { startBeforeMove = mix.tracks[index].start }
        mix.moveMarker(of: index, to: frame)
        open?.mix = mix
        rest(at: mix.tracks[index].start)
    }

    func endMove() {
        guard let previous = startBeforeMove else { return }
        startBeforeMove = nil
        guard open?.mix.tracks[selected].start != previous else { return }
        save()
        registerMoveUndo(of: selected, to: previous)
    }

    private func registerMoveUndo(of index: Int, to frame: Int64) {
        registerUndo("Move Marker") { session in
            session.startBeforeMove = nil
            session.select(index)
            session.moveMarker(of: index, to: frame)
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

    /// Plays from just before the marker to just after it.
    func listenToJoin() {
        guard let mix = open?.mix else { return }
        let start = mix.seconds(mix.tracks[selected].start)
        listen(to: .join) { $0.play(.join, from: start - 4, to: start + 6, while: $1) }
    }

    func listenToTrack() {
        guard let mix = open?.mix else { return }
        let start = mix.seconds(mix.tracks[selected].start)
        let end = start + mix.lengthInSeconds(of: selected)
        listen(to: .track) { $0.play(.track, from: start, to: end, while: $1) }
    }

    /// Plays on from the playhead.
    func listenToMix() {
        listen(to: .mix) { $0.playMix(while: $1) }
    }

    /// Stops the passage if it is already playing.
    private func listen(to passage: Player.Passage, play: (Player, @escaping @MainActor () -> Bool) -> Void) {
        guard let player = open?.player else { return }
        if player.playing == passage {
            player.stop()
            return
        }
        guard !Self.isRecording else {
            notice = Problem(headline: "RECORDING", detail: "Stop recording to listen.")
            return
        }
        notice = nil
        play(player) { !Self.isRecording }
    }

    /// The recorder would pick up anything Sideburn plays.
    private static var isRecording: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: "me.raycashmore.sideburn.recorder").isEmpty
    }

    // MARK: Saving

    private func editMarkers(_ change: (inout Mix) -> Void) {
        startBeforeMove = nil
        open?.player.stop()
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

import AppKit
import Observation
import SideburnMix
import UniformTypeIdentifiers

/// The recording on the deck, and every change made to its markers and names.
@MainActor @Observable
final class MixSession {
    enum Step { case mark, name }

    struct Problem {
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
    private(set) var problem: Problem?
    private(set) var step = Step.mark
    private(set) var selected = 0
    @ObservationIgnored var undoManager: UndoManager?
    @ObservationIgnored private var startBeforeMove: Int64?

    // MARK: Opening

    func chooseRecording() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType("com.apple.coreaudio-format")].compactMap { $0 }
        panel.prompt = "Open"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        openRecording(at: url)
    }

    func openRecording(at url: URL) {
        guard !isReading else { return }
        endMove()
        open?.player.stop()
        isReading = true
        problem = nil
        Task {
            defer { isReading = false }
            do {
                let waveform = try await Task.detached { try Waveform(recording: url) }.value
                let file = MixFile(recording: url)
                let mix = try file.load(length: waveform.length, sampleRate: waveform.sampleRate)
                open = OpenMix(
                    name: url.deletingPathExtension().lastPathComponent, file: file, waveform: waveform,
                    player: try Player(recording: url), mix: mix)
                undoManager?.removeAllActions(withTarget: self)
                step = .mark
                selected = min(1, mix.tracks.count - 1)
            } catch {
                open = nil
                problem = Problem(headline: "CAN'T OPEN", detail: Self.explain(error, opening: url))
            }
        }
    }

    private static func explain(_ error: Error, opening url: URL) -> String {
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
        open?.player.stop()
        self.step = step
    }

    func select(_ index: Int) {
        guard index != selected else { return }
        open?.player.stop()
        selected = index
    }

    // MARK: Markers

    func addMarker() {
        guard let mix = open?.mix, mix.canAddMarker(in: selected) else { return }
        let index = selected + 1
        edit { $0.addMarker(in: index - 1) }
        selected = index
        registerUndo("Add Marker") { $0.removeMarker(of: index) }
    }

    func removeSelectedMarker() { removeMarker(of: selected) }

    private func removeMarker(of index: Int) {
        var removed: Track?
        edit { removed = $0.removeMarker(of: index) }
        guard let removed else { return }
        selected = index - 1
        registerUndo("Remove Marker") { $0.restore(removed, at: index) }
    }

    private func restore(_ track: Track, at index: Int) {
        edit { $0.restore(track, at: index) }
        selected = index
        registerUndo("Add Marker") { $0.removeMarker(of: index) }
    }

    func nudgeMarker(bySeconds seconds: Double) {
        guard let mix = open?.mix else { return }
        moveMarker(to: mix.tracks[selected].start + Int64(seconds * mix.sampleRate))
        endMove()
    }

    /// Follows a drag. Nothing is saved until `endMove`.
    func moveMarker(to frame: Int64) {
        guard let start = open?.mix.tracks[selected].start else { return }
        if startBeforeMove == nil { startBeforeMove = start }
        open?.player.stop()
        open?.mix.moveMarker(of: selected, to: frame)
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
            session.selected = index
            session.moveMarker(to: frame)
            session.endMove()
        }
    }

    private func registerUndo(_ name: String, _ action: @escaping @MainActor (MixSession) -> Void) {
        undoManager?.registerUndo(withTarget: self) { session in
            MainActor.assumeIsolated { action(session) }
        }
        undoManager?.setActionName(name)
    }

    // MARK: Names

    func name(_ index: Int, title: String) {
        guard open?.mix.tracks[index].title != title else { return }
        edit { $0.name(index, title: title) }
    }

    func name(_ index: Int, artist: String) {
        guard open?.mix.tracks[index].artist != artist else { return }
        edit { $0.name(index, artist: artist) }
    }

    // MARK: Listening

    /// Plays from just before the marker to just after it.
    func listenToJoin() {
        guard let mix = open?.mix else { return }
        let start = mix.seconds(mix.tracks[selected].start)
        listen(from: start - 4, to: start + 6)
    }

    func listenToTrack() {
        guard let mix = open?.mix else { return }
        let start = mix.seconds(mix.tracks[selected].start)
        listen(from: start, to: start + mix.lengthInSeconds(of: selected))
    }

    private func listen(from start: Double, to end: Double) {
        guard let player = open?.player else { return }
        if player.isPlaying {
            player.stop()
            return
        }
        // The recorder would pick up the playback.
        guard NSRunningApplication.runningApplications(withBundleIdentifier: Self.recorderID).isEmpty else {
            problem = Problem(headline: "RECORDING", detail: "Stop recording to listen.")
            return
        }
        problem = nil
        player.play(from: start, to: end)
    }

    private static let recorderID = "me.raycashmore.sideburn.recorder"

    // MARK: Saving

    private func edit(_ change: (inout Mix) -> Void) {
        guard open != nil else { return }
        open?.player.stop()
        change(&open!.mix)
        save()
    }

    private func save() {
        guard let open else { return }
        do {
            try open.file.save(open.mix)
            problem = nil
        } catch {
            problem = Problem(headline: "NOT SAVED", detail: error.localizedDescription)
        }
    }
}

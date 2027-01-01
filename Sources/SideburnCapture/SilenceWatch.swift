/// Spots a recording that is silent while apps claim to be playing.
///
/// macOS reports no error when permission is denied or a source is protected:
/// the tap simply delivers zeros. Exact zeros over several seconds of playback
/// are the only evidence available.
struct SilenceWatch {
    static let patience: Double = 5

    /// Why nothing is being recorded, once it has gone on long enough to mention.
    private(set) var silence: RecordingStatus.Silence?
    private var secondsWithoutSound: Double = 0

    private var silentSeconds: Double = 0
    private var hasWarned = false

    /// Returns true once per silent stretch, when it deserves a warning.
    mutating func observe(peak: Float, seconds: Double, isSomethingPlaying: Bool) -> Bool {
        secondsWithoutSound = peak == 0 ? secondsWithoutSound + seconds : 0
        defer {
            if secondsWithoutSound < Self.patience {
                silence = nil
            } else {
                silence = isSomethingPlaying ? .blocked : .nothingPlaying
            }
        }
        guard peak == 0, isSomethingPlaying else {
            silentSeconds = 0
            hasWarned = false
            return false
        }
        silentSeconds += seconds
        guard silentSeconds >= Self.patience, !hasWarned else { return false }
        hasWarned = true
        return true
    }
}

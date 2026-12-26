/// Spots a recording that is silent while apps claim to be playing.
///
/// macOS reports no error when permission is denied or a source is protected:
/// the tap simply delivers zeros. Exact zeros over several seconds of playback
/// are the only evidence available.
struct SilenceWatch {
    static let patience: Double = 5

    private var silentSeconds: Double = 0
    private var hasWarned = false

    /// Returns true once per silent stretch, when it deserves a warning.
    mutating func observe(peak: Float, seconds: Double, isSomethingPlaying: Bool) -> Bool {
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

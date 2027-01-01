import DiscRecording

/// Writes a prepared disc with the first CD burner found.
public struct DiscBurner {
    public enum Mode {
        /// The laser stays off and the disc stays blank.
        case rehearsal
        case burn
    }

    /// An audio CD starts with two seconds of silence. Players skip it.
    static let leadingGap = 150

    private let device: DRDevice

    public init() throws {
        guard let device = (DRDevice.devices() as? [DRDevice])?.first(where: { $0.writesCD() }) else {
            throw DiscError(description: "No CD burner is connected")
        }
        self.device = device
    }

    /// Blocks until the burn ends.
    public func write(_ disc: PreparedDisc, mode: Mode, report: (String) -> Void) throws {
        try check(disc, mode: mode)
        let layout = try Self.layout(for: disc)
        guard let burn = DRBurn(for: device) else {
            throw DiscError(description: "\(device.displayName() ?? "The drive") is not available")
        }
        var properties: [AnyHashable: Any] = [
            DRBurnTestingKey: mode == .rehearsal,
            DRBurnStrategyKey: DRBurnStrategyCDSAO as Any,
            DRBurnStrategyIsRequiredKey: true,
            DRBurnAppendableKey: false,
            DRBurnVerifyDiscKey: false,
            DRBurnUnderrunProtectionKey: true,
            DRBurnCompletionActionKey: DRBurnCompletionActionEject as Any,
            DRBurnFailureActionKey: DRBurnFailureActionNone as Any,
            DRCDTextKey: try Self.names(for: disc),
        ]
        // The slowest speed is the kindest to older players.
        let media = device.status()?[DRDeviceMediaInfoKey as String] as? [String: Any]
        let speeds =
            media?[DRDeviceBurnSpeedsKey] as? [NSNumber] ?? []
        if let speed = speeds.min(by: { $0.floatValue < $1.floatValue }) {
            properties[DRBurnRequestedSpeedKey] = speed
            report(String(format: "Speed %.0fx", speed.floatValue / DRDeviceBurnSpeedCD1x))
        }
        burn.setProperties(properties)
        guard burn.properties()?[DRBurnTestingKey as String] as? Bool == (mode == .rehearsal) else {
            throw DiscError(description: "macOS didn't accept the choice between a rehearsal and a burn")
        }
        burn.writeLayout(layout)
        try wait(for: burn, report: report)
    }

    private func check(_ disc: PreparedDisc, mode: Mode) throws {
        // Without test support, macOS turns a rehearsal into a real burn and gives no warning.
        guard mode == .burn || can(DRDeviceCanTestWriteCDKey) else {
            throw DiscError(description: "This drive can't rehearse, so a rehearsal would use up the disc")
        }
        guard can(DRDeviceCanWriteCDTextKey) else {
            throw DiscError(description: "This drive can't write the songs' names")
        }
        guard device.mediaIsPresent(), device.mediaIsBlank(), device.mediaType() == DRDeviceMediaTypeCDR else {
            throw DiscError(description: "Put a blank CD-R in the drive")
        }
        let free = Int(device.mediaSpaceFree().sectors())
        guard disc.sectors + Self.leadingGap <= free else {
            throw DiscError(description: "The mix needs \(disc.sectors) sectors and the disc has \(free)")
        }
    }

    private func can(_ capability: String) -> Bool {
        let capabilities = device.info()?[DRDeviceWriteCapabilitiesKey as String] as? [String: Any]
        return capabilities?[capability] as? Bool ?? false
    }

    /// Tracks follow each other with no gap. `DRPreGapIsRequiredKey` would insist on it, but the
    /// burn then fails on the LG drive. See docs/burning-discs.md.
    static func layout(for disc: PreparedDisc) throws -> [DRTrack] {
        try disc.tracks.enumerated().map { index, prepared in
            guard let track = DRTrack(forAudioFile: prepared.url.path), var properties = track.properties(),
                Int(track.length().sectors()) == prepared.sectors
            else { throw DiscError(description: "\(prepared.url.lastPathComponent) can't be used as a CD track") }
            properties[DRPreGapLengthKey] = DRMSF(frames: index == 0 ? UInt32(leadingGap) : 0)
            track.setProperties(properties)
            return track
        }
    }

    /// CD-Text, which some players show on their display.
    static func names(for disc: PreparedDisc) throws -> DRCDTextBlock {
        guard disc.tracks.allSatisfy({ !$0.title.isEmpty }) else {
            throw DiscError(description: "Name every song first")
        }
        guard let block = DRCDTextBlock(language: "en", encoding: UInt(DRCDTextEncodingISOLatin1Modified)) else {
            throw DiscError(description: "The songs' names can't be prepared")
        }
        block.setTrackDictionaries(
            [[DRCDTextTitleKey: "Sideburn", DRCDTextPerformerKey: "Various Artists"]]
                + disc.tracks.map { [DRCDTextTitleKey: latin($0.title), DRCDTextPerformerKey: latin($0.artist)] })
        guard block.flatten() == 0 else { throw DiscError(description: "The songs' names don't fit on the disc") }
        return block
    }

    /// CD-Text only holds Western European letters. Others are swapped for the nearest match.
    private static func latin(_ name: String) -> String {
        name.data(using: .isoLatin1, allowLossyConversion: true).flatMap { String(data: $0, encoding: .isoLatin1) }
            ?? ""
    }

    private func wait(for burn: DRBurn, report: (String) -> Void) throws {
        var lastReport = ""
        var lastStatus = Date.now
        while true {
            Thread.sleep(forTimeInterval: 0.5)
            guard let status = burn.status(), let state = status[DRStatusStateKey as String] as? String else {
                guard lastStatus.timeIntervalSinceNow > -60 else {
                    throw DiscError(description: "The drive stopped answering, so the disc may be unfinished")
                }
                continue
            }
            lastStatus = .now
            if state == DRStatusStateDone { return }
            if state == DRStatusStateFailed {
                let error = status[DRErrorStatusKey as String] as? [String: Any]
                let reason = error?[DRErrorStatusErrorStringKey] as? String ?? "unknown error"
                throw DiscError(description: "\(reason) \(error?[DRErrorStatusErrorInfoStringKey] as? String ?? "")")
            }
            let percent = (status[DRStatusPercentCompleteKey as String] as? Double).map { max(0, Int($0 * 10) * 10) }
            let message = "\(state.replacing("DRStatusState", with: "")) \(percent ?? 0)%"
            if message != lastReport { report(message) }
            lastReport = message
        }
    }
}

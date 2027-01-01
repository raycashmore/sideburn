import Foundation
import SideburnDisc

func clock(_ seconds: Int) -> String { String(format: "%d:%02d", seconds / 60, seconds % 60) }

func run(_ arguments: [String]) throws {
    let usage = DiscError(
        description: "usage: burn.sh prepare|rehearse|burn <recording.caf>, or burn.sh check <recording.caf> <disc>")
    guard arguments.count >= 2, ["prepare", "rehearse", "burn", "check"].contains(arguments[0]),
        arguments.count == (arguments[0] == "check" ? 3 : 2)
    else { throw usage }

    let disc = try PreparedDisc(
        recording: URL(filePath: arguments[1]), in: URL(filePath: "build/disc", directoryHint: .isDirectory))
    var start = 0
    for (index, track) in disc.tracks.enumerated() {
        print("\(index + 1). \(clock(start / 75)) \(track.artist) - \(track.title)")
        start += track.sectors
    }
    print("PREPARED: \(disc.tracks.count) tracks, \(clock(disc.sectors / 75))")
    if !disc.clippedSeconds.isEmpty {
        print("TOO LOUD, cut to the maximum: " + disc.clippedSeconds.map(clock).joined(separator: " "))
    }

    switch arguments[0] {
    case "rehearse":
        try DiscBurner().write(disc, mode: .rehearsal) { print($0) }
        print("REHEARSED: put the disc back in and check that it still reads as blank")
    case "burn":
        try DiscBurner().write(disc, mode: .burn) { print($0) }
        print("BURNED")
    case "check":
        let offset = try DiscCheck.compare(disc, with: URL(filePath: arguments[2], directoryHint: .isDirectory))
        print("MATCHES the prepared mix, read \(offset) frames off")
    default: break
    }
}

// Losing whatever reads the output must not stop a burn partway.
signal(SIGPIPE, SIG_IGN)
setvbuf(stdout, nil, _IOLBF, 0)
do {
    try run(Array(CommandLine.arguments.dropFirst()))
} catch {
    print("FAILED: \(error)")
    exit(1)
}

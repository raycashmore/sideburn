import Dispatch
import Foundation
import SideburnCapture

setvbuf(stdout, nil, _IOLBF, 0)

func fail(_ message: String) -> Never {
    print("FAILED: \(message)")
    exit(1)
}

let arguments = CommandLine.arguments.dropFirst()
guard let path = arguments.first else {
    fail("usage: SideburnRecorder <output.caf> [seconds]")
}
let seconds = arguments.dropFirst().first.map { text in
    guard let seconds = Double(text), seconds > 0 else { fail("\(text) is not a number of seconds") }
    return seconds
}

@Sendable func finish(_ recorder: Recorder, after failure: Error? = nil) -> Never {
    do {
        let summary = try recorder.stop()
        let peak = summary.peak > 0 ? String(format: "%.1f dBFS", 20 * log10(summary.peak)) : "silent"
        print(
            String(format: "SAVED: %.2f s at %.0f Hz", summary.seconds, summary.sampleRate)
                + ", peak \(peak), dropped frames \(summary.droppedFrames), interruptions \(summary.interruptions)")
    } catch {
        fail("\(failure ?? error)")
    }
    if let failure { fail("\(failure)") }
    exit(0)
}

// The failure handler needs the recorder, which needs the handler first.
nonisolated(unsafe) var activeRecorder: Recorder?
let recorder = Recorder(
    url: URL(fileURLWithPath: path),
    report: { print($0) },
    onFailure: { error in
        DispatchQueue.main.async {
            guard let activeRecorder else { fail("\(error)") }
            finish(activeRecorder, after: error)
        }
    })
activeRecorder = recorder

// Starting blocks until any permission prompt is answered.
print("STARTING: pid \(ProcessInfo.processInfo.processIdentifier). If macOS asks to record audio, choose Allow")
do {
    try recorder.start()
} catch {
    fail("\(error)")
}
print("RECORDING")

let stopSignals = [SIGINT, SIGTERM].map { number in
    signal(number, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
    source.setEventHandler { finish(recorder) }
    source.resume()
    return source
}
if let seconds {
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { finish(recorder) }
}
withExtendedLifetime(stopSignals) { dispatchMain() }

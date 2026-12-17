// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mixtape",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "MixtapeCapture"),
        .executableTarget(name: "MixtapeRecorder", dependencies: ["MixtapeCapture"]),
        .testTarget(name: "MixtapeCaptureTests", dependencies: ["MixtapeCapture"]),
    ]
)

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Sideburn",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "SideburnCapture"),
        .executableTarget(name: "SideburnRecorder", dependencies: ["SideburnCapture"]),
        .testTarget(name: "SideburnCaptureTests", dependencies: ["SideburnCapture"]),
    ]
)

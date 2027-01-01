// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Sideburn",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "SideburnCapture"),
        .executableTarget(name: "SideburnRecorder", dependencies: ["SideburnCapture"]),
        .testTarget(name: "SideburnCaptureTests", dependencies: ["SideburnCapture"]),
        .target(name: "SideburnMix"),
        .target(name: "SideburnDisc", dependencies: ["SideburnMix"]),
        .executableTarget(name: "SideburnBurner", dependencies: ["SideburnDisc", "SideburnMix"]),
        .testTarget(name: "SideburnDiscTests", dependencies: ["SideburnDisc", "SideburnMix"]),
        .executableTarget(name: "Sideburn", dependencies: ["SideburnCapture", "SideburnMix"]),
        .testTarget(name: "SideburnMixTests", dependencies: ["SideburnMix"]),
        .testTarget(name: "SideburnTests", dependencies: ["Sideburn", "SideburnCapture", "SideburnMix"]),
    ]
)

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DebateUtils",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "DebateFormats"),
        .target(name: "FlowModel", dependencies: ["DebateFormats"]),
        .target(name: "RoundClock", dependencies: ["DebateFormats"]),
        .testTarget(name: "DebateFormatsTests", dependencies: ["DebateFormats"]),
        .testTarget(name: "FlowModelTests", dependencies: ["FlowModel", "DebateFormats"]),
        .testTarget(name: "RoundClockTests", dependencies: ["RoundClock", "DebateFormats"]),
    ]
)

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DebateUtils",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", from: "0.9.19"),
    ],
    targets: [
        .target(name: "DebateFormats"),
        .target(name: "FlowModel", dependencies: ["DebateFormats"]),
        .target(name: "RoundClock", dependencies: ["DebateFormats"]),
        .target(
            name: "EvidenceIndex", dependencies: ["ZIPFoundation"],
            linkerSettings: [.linkedLibrary("sqlite3")]),
        .target(
            name: "RoundStore", dependencies: ["DebateFormats", "FlowModel", "RoundClock", "EvidenceIndex"]),
        .executableTarget(
            name: "DebateUtils",
            dependencies: ["DebateFormats", "FlowModel", "RoundClock", "EvidenceIndex", "RoundStore"]),
        .testTarget(name: "DebateFormatsTests", dependencies: ["DebateFormats"]),
        .testTarget(name: "FlowModelTests", dependencies: ["FlowModel", "DebateFormats"]),
        .testTarget(name: "RoundClockTests", dependencies: ["RoundClock", "DebateFormats"]),
        .testTarget(name: "EvidenceIndexTests", dependencies: ["EvidenceIndex", "ZIPFoundation"]),
        .testTarget(name: "RoundStoreTests", dependencies: ["RoundStore"]),
        .testTarget(name: "DebateUtilsTests", dependencies: ["DebateUtils"]),
    ]
)

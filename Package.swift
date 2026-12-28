// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SoundSplit",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SoundSplitCore"),
        .executableTarget(name: "SoundSplit", dependencies: ["SoundSplitCore"]),
        .executableTarget(name: "SoundSplitHelper", dependencies: ["SoundSplitCore"]),
        .testTarget(name: "SoundSplitCoreTests", dependencies: ["SoundSplitCore"]),
    ])

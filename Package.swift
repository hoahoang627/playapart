// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PlayApart",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "PlayApartCore"),
        .executableTarget(name: "PlayApart", dependencies: ["PlayApartCore"]),
        .executableTarget(name: "PlayApartHelper", dependencies: ["PlayApartCore"]),
        .testTarget(name: "PlayApartCoreTests", dependencies: ["PlayApartCore"]),
    ])

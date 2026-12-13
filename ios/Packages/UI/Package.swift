// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "UI",
    platforms: [.iOS(.v26), .macOS(.v14)],
    products: [
        .library(name: "UI", targets: ["UI"]),
    ],
    dependencies: [
        .package(path: "../Catalog"),
        .package(path: "../NowPlayingResolver"),
        .package(path: "../Playback"),
    ],
    targets: [
        .target(name: "UI", dependencies: ["Catalog", "NowPlayingResolver", "Playback"]),
        .testTarget(name: "UITests", dependencies: ["UI"]),
    ]
)

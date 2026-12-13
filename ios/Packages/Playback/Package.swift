// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Playback",
    platforms: [.iOS(.v26), .macOS(.v14)],
    products: [
        .library(name: "Playback", targets: ["Playback"]),
    ],
    dependencies: [
        .package(path: "../Catalog"),
        .package(path: "../NowPlayingResolver"),
    ],
    targets: [
        .target(name: "Playback", dependencies: ["Catalog", "NowPlayingResolver"]),
        .testTarget(name: "PlaybackTests", dependencies: ["Playback"]),
    ]
)

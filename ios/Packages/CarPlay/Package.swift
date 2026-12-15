// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "EchoCarPlay",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "EchoCarPlay", targets: ["EchoCarPlay"]),
    ],
    dependencies: [
        .package(path: "../Catalog"),
        .package(path: "../Playback"),
    ],
    targets: [
        // Note: CarPlay audio entitlement (com.apple.developer.carplay-audio) needs
        // Apple approval before the CarPlay UI can be built. Apply during M0.
        .target(name: "EchoCarPlay", dependencies: ["Catalog", "Playback"], path: "Sources/CarPlay"),
        .testTarget(name: "EchoCarPlayTests", dependencies: ["EchoCarPlay"], path: "Tests/CarPlayTests"),
    ]
)

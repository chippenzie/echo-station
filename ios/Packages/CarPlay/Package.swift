// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "CarPlay",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "CarPlay", targets: ["CarPlay"]),
    ],
    dependencies: [
        .package(path: "../Catalog"),
        .package(path: "../Playback"),
    ],
    targets: [
        // Note: CarPlay audio entitlement (com.apple.developer.carplay-audio) needs
        // Apple approval before the CarPlay UI can be built. Apply during M0.
        .target(name: "CarPlay", dependencies: ["Catalog", "Playback"]),
        .testTarget(name: "CarPlayTests", dependencies: ["CarPlay"]),
    ]
)

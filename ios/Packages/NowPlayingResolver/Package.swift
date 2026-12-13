// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "NowPlayingResolver",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "NowPlayingResolver", targets: ["NowPlayingResolver"]),
    ],
    dependencies: [
        .package(path: "../Catalog"),
    ],
    targets: [
        .target(name: "NowPlayingResolver", dependencies: ["Catalog"]),
        .testTarget(
            name: "NowPlayingResolverTests",
            dependencies: ["NowPlayingResolver"],
            resources: [.copy("Resources")]
        ),
    ]
)

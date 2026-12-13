// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Catalog",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "Catalog", targets: ["Catalog"]),
    ],
    targets: [
        .target(name: "Catalog", resources: [.process("Resources")]),
        .testTarget(name: "CatalogTests", dependencies: ["Catalog"]),
    ]
)

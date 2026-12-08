// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OnCore",
    platforms: [.iOS("26.0"), .macOS("15.0")],
    products: [
        .library(name: "OnCore", targets: ["OnCore"]),
    ],
    targets: [
        .target(name: "OnCore"),
        .testTarget(name: "OnCoreTests", dependencies: ["OnCore"]),
    ]
)

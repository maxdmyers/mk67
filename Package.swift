// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MK67",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "MK67", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "MK67Tests", dependencies: ["MK67"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)

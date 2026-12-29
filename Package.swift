// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Yomu",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "YomuCore"),
        .executableTarget(name: "Yomu", dependencies: ["YomuCore"]),
        .testTarget(name: "YomuCoreTests", dependencies: ["YomuCore"]),
    ],
    swiftLanguageModes: [.v5]
)

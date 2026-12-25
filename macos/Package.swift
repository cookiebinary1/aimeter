// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AimeterBar",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "AimeterCore"),
        .executableTarget(name: "AimeterBar", dependencies: ["AimeterCore"]),
        .testTarget(name: "AimeterCoreTests", dependencies: ["AimeterCore"]),
    ]
)

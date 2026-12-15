// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PixelLife",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "WorldCore", targets: ["WorldCore"]),
        .library(name: "PixelArt", targets: ["PixelArt"]),
        .executable(name: "PixelLife", targets: ["PixelLife"]),
        .executable(name: "PixelCheck", targets: ["PixelCheck"]),
        .executable(name: "EpochCheck", targets: ["EpochCheck"]),
        .executable(name: "StormCheck", targets: ["StormCheck"]),
        .executable(name: "InstallerArt", targets: ["InstallerArt"])
    ],
    targets: [
        .target(name: "WorldCore"),
        .target(name: "ReleaseKit"),
        .target(name: "PixelArt", dependencies: ["WorldCore"]),
        .executableTarget(name: "PixelLife", dependencies: ["WorldCore", "PixelArt", "ReleaseKit"]),
        .executableTarget(name: "PixelCheck", dependencies: ["PixelArt", "WorldCore"]),
        .executableTarget(name: "EpochCheck", dependencies: ["WorldCore"], path: "Tests/EpochCheck"),
        .executableTarget(name: "StormCheck", dependencies: ["WorldCore"], path: "Tests/StormCheck"),
        .executableTarget(name: "InstallerArt", dependencies: ["PixelArt", "WorldCore"], path: "Tools/InstallerArt"),
        .testTarget(name: "PixelLifeTests", dependencies: ["PixelArt", "WorldCore", "ReleaseKit"])
    ]
)

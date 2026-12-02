// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MacPadDesignSystem",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "MacPadCore", targets: ["MacPadCore"]),
        .library(name: "MacPadUI", targets: ["MacPadUI"]),
        .executable(name: "MacPadShowcase", targets: ["MacPadShowcase"]),
        .executable(name: "MacPadPlus", targets: ["MacPadPlus"])
    ],
    targets: [
        .target(
            name: "MacPadCore",
            path: "Sources/MacPadCore"
        ),
        .target(
            name: "MacPadUI",
            path: "Sources/MacPadUI"
        ),
        .executableTarget(
            name: "MacPadShowcase",
            dependencies: ["MacPadUI"],
            path: "Sources/MacPadShowcase"
        ),
        .executableTarget(
            name: "MacPadPlus",
            dependencies: ["MacPadCore", "MacPadUI"],
            path: "Sources/MacPadPlus"
        ),
        .testTarget(
            name: "MacPadUITests",
            dependencies: ["MacPadUI", "MacPadCore"],
            path: "Tests/MacPadUITests"
        )
    ]
)

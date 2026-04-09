// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AiUseBar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "AiUseBarCore", targets: ["AiUseBarCore"]),
        .executable(name: "AiUseBar", targets: ["AiUseBarApp"])
    ],
    targets: [
        .target(
            name: "AiUseBarCore",
            path: "Sources/AiUseBarCore"
        ),
        .executableTarget(
            name: "AiUseBarApp",
            dependencies: ["AiUseBarCore"],
            path: "Sources/AiUseBarApp"
        ),
        .testTarget(
            name: "AiUseBarCoreTests",
            dependencies: ["AiUseBarCore"],
            path: "Tests/AiUseBarCoreTests"
        )
    ]
)

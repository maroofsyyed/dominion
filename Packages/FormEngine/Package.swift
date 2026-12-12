// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FormEngine",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "FormEngine", targets: ["FormEngine"]),
        .executable(name: "dominion-eval", targets: ["dominion-eval"]),
    ],
    targets: [
        .target(
            name: "FormEngine",
            resources: [.copy("Resources/Exercises"), .copy("Resources/Ghost")]
        ),
        .executableTarget(
            name: "dominion-eval",
            dependencies: ["FormEngine"]
        ),
        .testTarget(
            name: "FormEngineTests",
            dependencies: ["FormEngine"]
        ),
    ]
)

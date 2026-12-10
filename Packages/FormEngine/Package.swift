// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FormEngine",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "FormEngine", targets: ["FormEngine"]),
    ],
    targets: [
        .target(
            name: "FormEngine",
            resources: [.copy("Resources/Exercises")]
        ),
        .testTarget(
            name: "FormEngineTests",
            dependencies: ["FormEngine"]
        ),
    ]
)

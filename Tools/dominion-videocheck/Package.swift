// swift-tools-version:5.9
import PackageDescription

// The form-video QA gate (docs/VIDEO_PRODUCTION.md). A macOS tool, outside FormEngine, because it uses
// Vision and AVFoundation; the judging itself is FormEngine's ClipJudge, tested on every platform.
let package = Package(
    name: "dominion-videocheck",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../Packages/FormEngine")],
    targets: [
        .executableTarget(name: "dominion-videocheck",
                          dependencies: [.product(name: "FormEngine", package: "FormEngine")]),
        // Route K: draws keyframe skeletons and measures keyframe stills with Vision (VIDEO_PRODUCTION.md).
        .executableTarget(name: "dominion-keyframe",
                          dependencies: [.product(name: "FormEngine", package: "FormEngine")]),
    ]
)

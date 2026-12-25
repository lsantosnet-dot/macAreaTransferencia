// swift-tools-version: 6.0
// Serve só para testar a lógica (`swift test`). O app é compilado pelo QuickClip.xcodeproj.
import PackageDescription

let package = Package(
    name: "QuickClipCore",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "QuickClipCore", path: "QuickClip/Core"),
        .testTarget(name: "QuickClipCoreTests", dependencies: ["QuickClipCore"], path: "Tests/QuickClipCoreTests"),
    ]
)

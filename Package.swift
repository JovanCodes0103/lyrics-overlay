// swift-tools-version:6.0
import PackageDescription
let package = Package(
    name: "LyricsOverlay",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "LyricsOverlay", path: "Sources/LyricsOverlay"),
        .testTarget(name: "LyricsOverlayTests", dependencies: ["LyricsOverlay"], path: "Tests/LyricsOverlayTests"),
    ]
)
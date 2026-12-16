// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "EdgeSlide",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "EdgeSlide",
            path: "Sources/EdgeSlide"
        )
    ],
    swiftLanguageModes: [.v5]
)

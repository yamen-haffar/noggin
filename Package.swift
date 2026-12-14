// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Noggin",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Noggin",
            path: "Sources/Noggin",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)

// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "JSONConsumer",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(name: "Swift-Story", path: "../.."),
        .package(path: "../../Adapters/StoryJSON")
    ],
    targets: [
        .executableTarget(name: "JSONConsumer", dependencies: [
            .product(name: "Story", package: "Swift-Story"),
            .product(name: "StoryJSON", package: "StoryJSON")
        ])
    ],
    swiftLanguageModes: [.v6]
)

// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ArchiveConsumer",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(name: "Swift-Story", path: "../.."),
        .package(path: "../../Adapters/StoryJSON")
    ],
    targets: [
        .executableTarget(name: "ArchiveConsumer", dependencies: [
            .product(name: "Story", package: "Swift-Story"),
            .product(name: "StoryJSON", package: "StoryJSON")
        ], resources: [.copy("Fixtures")]),
        .testTarget(name: "ArchiveConsumerTests", dependencies: ["ArchiveConsumer"])
    ],
    swiftLanguageModes: [.v6]
)

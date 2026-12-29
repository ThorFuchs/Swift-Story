// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Swift-Story",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "Story", targets: ["Story"])],
    targets: [
        .target(name: "Story"),
        .testTarget(name: "StoryTests", dependencies: ["Story"])
    ],
    swiftLanguageModes: [.v6]
)

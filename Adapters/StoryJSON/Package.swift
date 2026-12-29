// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "StoryJSON",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "StoryJSON", targets: ["StoryJSON"])],
    dependencies: [
        .package(name: "Swift-Story", path: "../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", exact: "2.2.0")
    ],
    targets: [
        .target(name: "StoryJSON", dependencies: [
            .product(name: "Story", package: "Swift-Story"),
            .product(name: "JSON", package: "Swift-JSON"),
            .product(name: "JSONSchema", package: "Swift-JSON"),
            .product(name: "JSONPatch", package: "Swift-JSON")
        ], resources: [.copy("story-v1.schema.json")]),
        .testTarget(name: "StoryJSONTests", dependencies: [
            "StoryJSON", .product(name: "Story", package: "Swift-Story"),
            .product(name: "JSON", package: "Swift-JSON")
        ])
    ],
    swiftLanguageModes: [.v6]
)

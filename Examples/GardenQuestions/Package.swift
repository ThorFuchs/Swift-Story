// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GardenQuestions",
    platforms: [.macOS(.v15)],
    dependencies: [.package(name: "Swift-Story", path: "../..")],
    targets: [
        .executableTarget(name: "GardenQuestions", dependencies: [.product(name: "Story", package: "Swift-Story")]),
        .testTarget(name: "GardenQuestionsTests", dependencies: ["GardenQuestions"])
    ],
    swiftLanguageModes: [.v6]
)

// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GardenReview",
    platforms: [.macOS(.v15)],
    dependencies: [.package(name: "Swift-Story", path: "../..")],
    targets: [
        .target(name: "GardenReview", dependencies: [.product(name: "Story", package: "Swift-Story")]),
        .executableTarget(name: "Garden", dependencies: ["GardenReview"]),
        .testTarget(name: "GardenReviewTests", dependencies: ["GardenReview"], resources: [.copy("Fixtures")])
    ],
    swiftLanguageModes: [.v6]
)

// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Consumer",
    platforms: [.macOS(.v15)],
    products: [.library(name: "GardenExample", targets: ["GardenExample"])],
    dependencies: [.package(name: "Swift-Story", path: "../..")],
    targets: [
        .target(name: "GardenExample", dependencies: [.product(name: "Story", package: "Swift-Story")]),
        .executableTarget(name: "Consumer", dependencies: [
            "GardenExample",
            .product(name: "Story", package: "Swift-Story")
        ])
    ],
    swiftLanguageModes: [.v6]
)

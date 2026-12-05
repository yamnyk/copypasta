// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CopypastaCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CopypastaCore", targets: ["CopypastaCore"])
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0")
    ],
    targets: [
        .target(
            name: "CopypastaCore",
            dependencies: [.product(name: "GRDB", package: "GRDB.swift")]
        ),
        .testTarget(
            name: "CopypastaCoreTests",
            dependencies: ["CopypastaCore"]
        ),
    ]
)

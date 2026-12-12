// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GameCat",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "GameCatCore", targets: ["GameCatCore"])
    ],
    targets: [
        .target(
            name: "GameCatCore",
            path: "Sources/GameCatCore",
            resources: [.copy("Scenes")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(name: "GameCatStorage", dependencies: ["GameCatCore"], path: "GameCat/Storage"),
        .testTarget(name: "StorageTests", dependencies: ["GameCatStorage", "GameCatCore"]),
        .testTarget(
            name: "GameCatCoreTests",
            dependencies: ["GameCatCore"],
            path: "Tests/GameCatCoreTests",
            swiftSettings: [.swiftLanguageMode(.v6)]
        )
    ]
)

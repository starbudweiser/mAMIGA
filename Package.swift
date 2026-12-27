// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "mAMIGA",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "Partage", path: "Sources/Partage"),
        .target(name: "Coeur", dependencies: ["Partage"], path: "Sources/Coeur", linkerSettings: [.linkedLibrary("sqlite3"), .linkedLibrary("z")]),
        .executableTarget(name: "mAMIGA", dependencies: ["Coeur", "Partage"], path: "Sources/mAMIGA"),
        .testTarget(name: "CoeurTests", dependencies: ["Coeur"], path: "Tests/CoeurTests"),
    ]
)

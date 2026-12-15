// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WorklogPanel",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "WorklogCore", path: "Sources/Backend"),
        .executableTarget(name: "WorklogPanel", dependencies: ["WorklogCore"], path: "Sources/Frontend"),
        .testTarget(name: "WorklogCoreTests", dependencies: ["WorklogCore"], path: "Tests/BackendTests"),
    ]
)

// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Poda",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "Poda",
            dependencies: [],
            path: "Sources",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "PodaTests",
            dependencies: ["Poda"],
            path: "Tests"
        )
    ]
)

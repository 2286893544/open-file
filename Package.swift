// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "OpenFile",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "OpenFile", targets: ["OpenFile"]),
        .executable(name: "OpenFilePreview", targets: ["OpenFilePreview"])
    ],
    targets: [
        .target(
            name: "OpenFileApp",
            path: "Sources/OpenFileApp"
        ),
        .executableTarget(
            name: "OpenFile",
            dependencies: ["OpenFileApp"],
            path: "Sources/OpenFileMenuBar"
        ),
        .executableTarget(
            name: "OpenFilePreview",
            dependencies: ["OpenFileApp"],
            path: "Sources/OpenFilePreview"
        ),
        .testTarget(
            name: "OpenFileAppTests",
            dependencies: ["OpenFileApp"],
            path: "Tests/OpenFileAppTests"
        )
    ]
)

// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "NotchPrompt",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(name: "NotchPromptKit", targets: ["NotchPromptKit"]),
        .executable(name: "NotchPrompt", targets: ["NotchPrompt"]),
    ],
    targets: [
        .target(
            name: "NotchPromptKit",
            path: "Sources/NotchPrompt",
            exclude: ["App"]
        ),
        .executableTarget(
            name: "NotchPrompt",
            dependencies: ["NotchPromptKit"],
            path: "AppMain"
        ),
        .executableTarget(
            name: "NotchPromptSelfCheck",
            dependencies: ["NotchPromptKit"],
            path: "SelfCheck"
        ),
    ]
)

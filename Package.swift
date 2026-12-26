// swift-tools-version: 5.9
import PackageDescription

/// SwiftPM 5.9 exposes complete concurrency checking only through unsafe flags.
let strictSourceSettings: [SwiftSetting] = [
    .unsafeFlags([
        "-warnings-as-errors",
        "-strict-concurrency=complete",
    ]),
]

let package = Package(
    name: "filbert",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(
            url: "https://github.com/sparkle-project/Sparkle",
            exact: "2.9.6"
        ),
    ],
    targets: [
        .target(
            name: "Core",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "ZAIProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/ZAI",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "ClaudeCodeProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/ClaudeCode",
            resources: [
                .copy("Resources/ProviderGlyph.png"),
                .copy("Resources/ProviderGlyph@2x.png"),
                .process("Resources/Localizable.xcstrings"),
            ],
            swiftSettings: strictSourceSettings
        ),
        .executableTarget(
            name: "ClaudeCodeStatuslineHelper",
            dependencies: ["Core"],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "DeepSeekProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/DeepSeek",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "OpenAICodexProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/OpenAICodex",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "OpenCodeGoProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/OpenCodeGo",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "CursorProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/Cursor",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "GeminiCLIProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/GeminiCLI",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "AntigravityProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/Antigravity",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "KimiAPIProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/KimiAPI",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "KimiCodeProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/KimiCode",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .target(
            name: "ZAIAPIProvider",
            dependencies: ["Core"],
            path: "Sources/Providers/ZAIAPI",
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .executableTarget(
            name: "App",
            dependencies: [
                "Core",
                .product(name: "Sparkle", package: "Sparkle"),
                "ClaudeCodeStatuslineHelper",
                "ZAIProvider",
                "ClaudeCodeProvider",
                "DeepSeekProvider",
                "OpenAICodexProvider",
                "OpenCodeGoProvider",
                "CursorProvider",
                "GeminiCLIProvider",
                "AntigravityProvider",
                "KimiAPIProvider",
                "KimiCodeProvider",
                "ZAIAPIProvider",
            ],
            resources: [.process("Resources")],
            swiftSettings: strictSourceSettings
        ),
        .testTarget(
            name: "CoreTests",
            dependencies: ["Core"]
        ),
        .testTarget(
            name: "ZAIProviderTests",
            dependencies: ["ZAIProvider"],
            path: "Tests/ZAIProviderTests",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "ClaudeCodeProviderTests",
            dependencies: ["ClaudeCodeProvider", "ClaudeCodeStatuslineHelper"],
            path: "Tests/ClaudeCodeProviderTests",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "DeepSeekProviderTests",
            dependencies: ["DeepSeekProvider"],
            path: "Tests/DeepSeekProviderTests",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "OpenAICodexProviderTests",
            dependencies: ["OpenAICodexProvider"],
            path: "Tests/OpenAICodexProviderTests",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "OpenCodeGoProviderTests",
            dependencies: ["OpenCodeGoProvider"],
            path: "Tests/OpenCodeGoProviderTests",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "CursorProviderTests",
            dependencies: ["CursorProvider"],
            path: "Tests/CursorProviderTests"
        ),
        .testTarget(
            name: "GeminiCLIProviderTests",
            dependencies: ["GeminiCLIProvider"],
            path: "Tests/GeminiCLIProviderTests",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "AntigravityProviderTests",
            dependencies: ["AntigravityProvider"],
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "KimiAPIProviderTests",
            dependencies: ["KimiAPIProvider"],
            path: "Tests/KimiAPIProviderTests",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "KimiCodeProviderTests",
            dependencies: ["KimiCodeProvider"],
            path: "Tests/KimiCodeProviderTests",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "ZAIAPIProviderTests",
            dependencies: ["ZAIAPIProvider"],
            path: "Tests/ZAIAPIProviderTests",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "AppTests",
            dependencies: ["App"],
            path: "Tests/AppTests"
        ),
    ]
)

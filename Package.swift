// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "swift-gherkin",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(name: "Gherkin", targets: ["Gherkin"]),
        .executable(name: "gherkin", targets: ["GherkinCLI"]),
        .executable(name: "gherkin-generate-tokens", targets: ["GherkinGenerateTokens"]),
    ],
    targets: [
        .target(
            name: "Gherkin",
            path: "Sources/swift-gherkin"
        ),
        .executableTarget(
            name: "GherkinCLI",
            dependencies: ["Gherkin"],
            path: "Sources/GherkinCLI"
        ),
        .executableTarget(
            name: "GherkinGenerateTokens",
            dependencies: ["Gherkin"],
            path: "Sources/GherkinGenerateTokens"
        ),
        .testTarget(
            name: "GherkinTests",
            dependencies: ["Gherkin"],
            path: "Tests/swift-gherkinTests"
        ),
    ]
)

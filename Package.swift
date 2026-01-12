// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AI-Screenshot-Organizer",
    platforms: [
        .macOS(.v14) // Required for latest SwiftUI and AI features
    ],
    products: [
        .executable(name: "AI-Screenshot-Organizer", targets: ["AI-Screenshot-Organizer"])
    ],
    dependencies: [
        // This pulls in the Google Gemini SDK
        .package(url: "https://github.com/google/generative-ai-swift", from: "0.5.0")
    ],
    targets: [
        .executableTarget(
            name: "AI-Screenshot-Organizer",
            dependencies: [
                // Link the Gemini product to your app
                .product(name: "GoogleGenerativeAI", package: "generative-ai-swift")
            ]
        )
    ]
)
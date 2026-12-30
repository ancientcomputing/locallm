// swift-tools-version: 6.4
import Foundation
import PackageDescription

// ChatDK Chat — the Quickstart's chat, grown up with the LocalLM Chat Development Kit (ChatDK): saved chats, a
// model that runs on this Mac, long chats that are summarized and searched, file tools that ask before they change
// your files, and a safe quit.
//
// Core comes from the Components package (../../Components), so this manifest must not declare its own
// LocalLMLabSDKCore binaryTarget: two packages declaring a target of the same name is a hard SwiftPM error.
//
// Requires macOS 27 + Xcode 27 (open-weight models need macOS 27).

struct SDKRelease {
    let inferenceURL: String
    let inferenceChecksum: String
}

// Add an entry whenever a new Inference.xcframework release is published. Build against another
// published version: set LOCALLM_SDK_VERSION in your shell (works for `swift build` / CI, NOT inside
// Xcode), or edit `defaultSDKVersion` here.
let defaultSDKVersion = "3.2.0-GA"

let knownSDKReleases: [String: SDKRelease] = [
    "3.2.0-GA": SDKRelease(
        inferenceURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.2.0-GA/LocalLMLabSDKInference-3.2.0-GA.xcframework.zip",
        inferenceChecksum: "4621946b8f1a0cc3d858c8c733740aa624fb39837b98d2fc4052b2927d4c6bde"
    ),
]

func failManifest(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let requested = ProcessInfo.processInfo.environment["LOCALLM_SDK_VERSION"] ?? defaultSDKVersion
guard let sdk = knownSDKReleases[requested] else {
    failManifest("""
    error: Unknown LOCALLM_SDK_VERSION "\(requested)".
    Known versions: \(knownSDKReleases.keys.sorted().joined(separator: ", "))
    """)
}

let package = Package(
    name: "ChatDKChat",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "LocalLMLabSDKInference", targets: ["LocalLMLabSDKInference"])
    ],
    dependencies: [
        .package(path: "../../Components"),
    ],
    targets: [
        .binaryTarget(
            name: "LocalLMLabSDKInference",
            url: sdk.inferenceURL,
            checksum: sdk.inferenceChecksum
        ),
        .executableTarget(
            name: "ChatDKChat",
            dependencies: [
                .product(name: "LocalLMLabSDKCore", package: "Components"),
                .product(name: "LocalLMLabSDKComponents", package: "Components"),
                "LocalLMLabSDKInference",
            ],
            linkerSettings: [
                // Bare SwiftPM executables get no LC_RPATH; SwiftPM extracts the xcframework
                // slices next to the built binary. Same fix as mcp-chat / model-switch.
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path"])
            ]
        )
    ]
)

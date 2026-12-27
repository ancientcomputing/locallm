// swift-tools-version: 6.0
import Foundation
import PackageDescription

// VistaNova — a tiny local-first search engine: a SwiftUI .app built via project.yml/xcodegen
// (Apple on-device plus a downloadable MLX open-weight model, all local — no hosted providers).
// Like workspace-buddy-local and mlx-control-room, it links BOTH SDK binaries:
// LocalLMLabSDKCore.xcframework AND LocalLMLabSDKInference.xcframework (the MLX runtime). This
// manifest only vends those binaries as products for the Xcode project; the app's sources are built
// by the .xcodeproj, not by SwiftPM. Requires macOS 27 + Xcode 27.

struct SDKRelease {
    let coreURL: String
    let coreChecksum: String
    let inferenceURL: String
    let inferenceChecksum: String
}

// Both xcframework assets live on ONE GitHub Release per version — always matched.
// The SDK release this example builds against with no setup — what "clone, open in Xcode, Run" uses.
// Build against another published version: set LOCALLM_SDK_VERSION in your shell (works for
// `swift build` / CI, NOT inside Xcode), or edit `defaultSDKVersion` here. For a release not listed,
// add its entry (URL + the `.sha256` next to the zip on the GitHub release) or just replace the
// strings in place. Needs 3.1.0-GA or later: the search tool uses `ConcurrentTool`.
let defaultSDKVersion = "3.2.0-GA"

let knownSDKReleases: [String: SDKRelease] = [
    "3.1.0-GA": SDKRelease(
        coreURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.1.0-GA/LocalLMLabSDKCore-3.1.0-GA.xcframework.zip",
        coreChecksum: "8009048cc8e3f1a9545cb3b3ee8399c1a39f5a3f058fb0fa883d018421f62f5e",
        inferenceURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.1.0-GA/LocalLMLabSDKInference-3.1.0-GA.xcframework.zip",
        inferenceChecksum: "93c4d21284b611edba1fe02eb31f2a826e0aaff5fe755dcabc41255fcecaf267"
    ),
    "3.1.1-GA": SDKRelease(
        coreURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.1.1-GA/LocalLMLabSDKCore-3.1.1-GA.xcframework.zip",
        coreChecksum: "a80f981a44a479587def207ab70bf299aa55bcee7f2124c63abd499e7cfd2494",
        inferenceURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.1.1-GA/LocalLMLabSDKInference-3.1.1-GA.xcframework.zip",
        inferenceChecksum: "ba1100f71ba8ef2f4d2e659e7304c0642a65eec0780824e66bacaad821c27f7e"
    ),
    "3.2.0-GA": SDKRelease(
        coreURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.2.0-GA/LocalLMLabSDKCore-3.2.0-GA.xcframework.zip",
        coreChecksum: "cbf01ec4aa63ad1aacc83b9a5bdc6c1bb41bdc6e3b27bd63ebab4960b94dd938",
        inferenceURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.2.0-GA/LocalLMLabSDKInference-3.2.0-GA.xcframework.zip",
        inferenceChecksum: "8106f327c7bc8ee728c9c8041eead059ca99554847ecabba727a05c14161b254"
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
    name: "VistaNova",
    platforms: [.macOS("27.0")],
    products: [
        // Vend the binaries as library products so the XcodeGen .xcodeproj variant (project.yml)
        // can depend on them by name.
        .library(name: "LocalLMLabSDKCore", targets: ["LocalLMLabSDKCore"]),
        .library(name: "LocalLMLabSDKInference", targets: ["LocalLMLabSDKInference"])
    ],
    targets: [
        .binaryTarget(name: "LocalLMLabSDKCore", url: sdk.coreURL, checksum: sdk.coreChecksum),
        .binaryTarget(name: "LocalLMLabSDKInference", url: sdk.inferenceURL, checksum: sdk.inferenceChecksum),
    ]
)

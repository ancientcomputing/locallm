// swift-tools-version: 6.0
import Foundation
import PackageDescription

// LocalLMLabSDKComponents — the open-source, Apache 2.0-licensed companion package: prebuilt
// SwiftUI pieces (MCP server picker, OAuth waiting view, resource/prompt browsing, model
// picker, AI Models settings panel) built on LocalLMLabSDKCore's public API only.
//
// Depends on Core as a BINARY (LocalLMLabSDKCore.xcframework via a GitHub Release asset), same as
// examples/plate-today/Package.swift — copied verbatim from that file's
// SDKRelease/knownSDKReleases/failManifest pattern rather than reinvented, per that file's own
// comment pointing here.

// MARK: - Which SDK version to build against

struct SDKRelease {
    let url: String
    let checksum: String
}

// `defaultSDKVersion` is what this builds against with no setup — "clone, open in Xcode, Run".
// `knownSDKReleases` carries it plus the previous release. Build against another published
// version: set LOCALLM_SDK_VERSION in your shell (works for `swift build` / CI, NOT inside Xcode),
// or edit `defaultSDKVersion`. For a release not listed, add its entry (URL follows the pattern
// below; checksum is the `.sha256` next to the zip on that GitHub release). Keep this in step
// with `examples/model-switch/Package.swift`, which consumes Core through this package.
let defaultSDKVersion = "3.2.0-GA"

let knownSDKReleases: [String: SDKRelease] = [
    "2.3.0-GA": SDKRelease(
        url: "https://github.com/ancientcomputing/locallm/releases/download/v2.3.0-GA/LocalLMLabSDKCore-2.3.0-GA.xcframework.zip",
        checksum: "7821197d0cf5b4c92e36af5c537295e594afbb55d60d2f98b0773a3625403575"
    ),
    "2.3.1-GA": SDKRelease(
        url: "https://github.com/ancientcomputing/locallm/releases/download/v2.3.1-GA/LocalLMLabSDKCore-2.3.1-GA.xcframework.zip",
        checksum: "0dc1e30235607fa2991e13fc97ca1f5c87b1b60b33999570d09ac31ae0c7990c"
    ),
    "3.0.0-GA": SDKRelease(
        url: "https://github.com/ancientcomputing/locallm/releases/download/v3.0.0-GA/LocalLMLabSDKCore-3.0.0-GA.xcframework.zip",
        checksum: "2b286cfecae1f6596c64255d72550a30f6f3cfe8323e4aa2a5176a4275699451"
    ),
    "3.1.0-GA": SDKRelease(
        url: "https://github.com/ancientcomputing/locallm/releases/download/v3.1.0-GA/LocalLMLabSDKCore-3.1.0-GA.xcframework.zip",
        checksum: "8009048cc8e3f1a9545cb3b3ee8399c1a39f5a3f058fb0fa883d018421f62f5e"
    ),
    "3.1.1-GA": SDKRelease(
        url: "https://github.com/ancientcomputing/locallm/releases/download/v3.1.1-GA/LocalLMLabSDKCore-3.1.1-GA.xcframework.zip",
        checksum: "a80f981a44a479587def207ab70bf299aa55bcee7f2124c63abd499e7cfd2494"
    ),
    "3.2.0-GA": SDKRelease(
        url: "https://github.com/ancientcomputing/locallm/releases/download/v3.2.0-GA/LocalLMLabSDKCore-3.2.0-GA.xcframework.zip",
        checksum: "167af1457eb24853611e932962344719f7144a66b7626c82b1e5ca8c3b5e8fe1"
    ),
]

func failManifest(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let requestedSDKVersion = ProcessInfo.processInfo.environment["LOCALLM_SDK_VERSION"] ?? defaultSDKVersion

guard let sdkRelease = knownSDKReleases[requestedSDKVersion] else {
    failManifest("""
    error: Unknown LOCALLM_SDK_VERSION "\(requestedSDKVersion)".
    Known versions: \(knownSDKReleases.keys.sorted().joined(separator: ", "))
    """)
}

let package = Package(
    name: "LocalLMLabSDKComponents",
    platforms: [.macOS("26.0")],
    products: [
        .library(name: "LocalLMLabSDKComponents", targets: ["LocalLMLabSDKComponents"]),
        // Re-vend the Core binary so a downstream package that consumes Components can also
        // `import LocalLMLabSDKCore` without declaring its own (colliding) LocalLMLabSDKCore
        // binaryTarget. Used by examples/model-switch.
        .library(name: "LocalLMLabSDKCore", targets: ["LocalLMLabSDKCore"])
    ],
    targets: [
        .binaryTarget(
            name: "LocalLMLabSDKCore",
            url: sdkRelease.url,
            checksum: sdkRelease.checksum
        ),
        .target(name: "LocalLMLabSDKComponents", dependencies: ["LocalLMLabSDKCore"]),
        // View-model logic (onboarding, update, versions) — closure-driven, no provider/network/GPU needed.
        .testTarget(name: "LocalLMLabSDKComponentsTests", dependencies: ["LocalLMLabSDKComponents"]),
    ]
)

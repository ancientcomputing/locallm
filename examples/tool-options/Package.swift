// swift-tools-version: 6.0
import Foundation
import PackageDescription

// Tool Options — the open tools package's extension API in a small chat app: three options on the built-in Calendar,
// Reminders and Contacts tools, and a plug-in of its own (README).
//
// Core comes from Components (../../Components), which re-vends it, and the tools from ../../Tools: this manifest must
// NOT declare its own LocalLMLabSDKCore binaryTarget (two packages declaring one target is a SwiftPM error). Inference
// ships as a binaryTarget (a GitHub Release asset), for `--model mlx:<repo>`. Same SDKRelease/knownSDKReleases/
// failManifest gate as every other example here; the matching Core comes from Components' table for the same
// LOCALLM_SDK_VERSION, so keep the two in step.

struct SDKRelease {
    let inferenceURL: String
    let inferenceChecksum: String
}

let defaultSDKVersion = "3.1.0-RC"

let knownSDKReleases: [String: SDKRelease] = [
    // The checksum is filled in when 3.1.0-GA is published (the `.sha256` next to the zip on that release).
    "3.1.0-RC": SDKRelease(
        inferenceURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.1.0-RC/LocalLMLabSDKInference-3.1.0-RC.xcframework.zip",
        inferenceChecksum: "71d667319b32549adee43ea6d6432eba6a0bdc7ff8b00118afd086173bb04085"
    ),
    "3.1.0-GA": SDKRelease(
        inferenceURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.1.0-GA/LocalLMLabSDKInference-3.1.0-GA.xcframework.zip",
        inferenceChecksum: ""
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
guard !sdk.inferenceChecksum.isEmpty else {
    failManifest("error: LocalLMLabSDKInference \(requested) isn't published yet; this example needs the SDK 3.1 or later.")
}

let package = Package(
    name: "ToolOptions",
    platforms: [.macOS("27.0")],
    dependencies: [
        .package(path: "../../Components"),
        .package(path: "../../Tools"),
    ],
    targets: [
        .binaryTarget(name: "LocalLMLabSDKInference", url: sdk.inferenceURL, checksum: sdk.inferenceChecksum),
        .executableTarget(
            name: "ToolOptions",
            dependencies: [
                .product(name: "LocalLMLabSDKCore", package: "Components"),
                .product(name: "LocalLMLabSDKTools", package: "Tools"),
                // Only for `--model mlx:<repo>`: a local open model (Qwen3.8, say) instead of Apple's.
                "LocalLMLabSDKInference",
            ],
            linkerSettings: [
                // SwiftPM extracts the xcframework slices next to the built binary; point rpath there, as the other
                // examples do.
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path"])
            ]
        )
    ]
)

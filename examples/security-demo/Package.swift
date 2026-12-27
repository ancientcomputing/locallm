// swift-tools-version: 6.0
import Foundation
import PackageDescription

// Security Demo — how a host app turns a "Security settings" screen into the SDK's
// tool-authorization constructs (`limited(toMaxImpact:)` for selection, `ConfirmingToolAuthorizer`
// for per-call confirmation). A frontier model (Anthropic / OpenAI, via LocalLMLabSDKRemote) runs
// against a real Calendar and a real Todoist MCP server; the whole UI is the Security panel, a
// Run button, a timer, and an output pane. See README.md.
//
// Remote ships as a binaryTarget (a GitHub Release asset). Core + Components come from the
// Components package (../../Components) — this manifest must NOT declare its own
// LocalLMLabSDKCore binaryTarget: Components already declares that target, and two packages
// declaring a target of the same name is a hard SwiftPM error. Components re-vends Core as a
// `.library` product for exactly this. Same SDKRelease/knownSDKReleases/failManifest version
// gate as every other example here.

struct SDKRelease {
    let remoteURL: String
    let remoteChecksum: String
}

// Add an entry whenever a new Remote.xcframework release is published. The matching Core comes
// from Components' own knownSDKReleases table for the same LOCALLM_SDK_VERSION — keep the two
// in step.
// The SDK release these examples build against with no setup — what "clone, open in
// Xcode, Run" uses. `knownSDKReleases` carries this plus the previous release. Build
// against another published version: set LOCALLM_SDK_VERSION in your shell (works for
// `swift build` / CI, NOT inside Xcode), or edit `defaultSDKVersion` here. For a
// release not listed, add its entry (URL + the `.sha256` next to the zip on the
// GitHub release) or just replace the strings in place.
let defaultSDKVersion = "3.2.0-GA"

let knownSDKReleases: [String: SDKRelease] = [
    "2.3.0-GA": SDKRelease(
        remoteURL: "https://github.com/ancientcomputing/locallm/releases/download/v2.3.0-GA/LocalLMLabSDKRemote-2.3.0-GA.xcframework.zip",
        remoteChecksum: "dae65d45bea196f6cd2538328fad1a0e33eceae5fac5ee965183706ac942daaf"
    ),
    "2.3.1-GA": SDKRelease(
        remoteURL: "https://github.com/ancientcomputing/locallm/releases/download/v2.3.1-GA/LocalLMLabSDKRemote-2.3.1-GA.xcframework.zip",
        remoteChecksum: "79247d567ad5dddecd14b0cc7662ab1ac61a322c3507029abd9fd4fb093d9ab6"
    ),
    "3.0.0-GA": SDKRelease(
        remoteURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.0.0-GA/LocalLMLabSDKRemote-3.0.0-GA.xcframework.zip",
        remoteChecksum: "54ca50806e65d96a80ef928b56952bf9b827ba959bcb466c25088b3cb2995507"
    ),
    "3.1.0-GA": SDKRelease(
        remoteURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.1.0-GA/LocalLMLabSDKRemote-3.1.0-GA.xcframework.zip",
        remoteChecksum: "21e78a707cf675d34f20c09ad76d684b41ee90596774f8bafd929b5c7b66ec4b"
    ),
    "3.1.1-GA": SDKRelease(
        remoteURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.1.1-GA/LocalLMLabSDKRemote-3.1.1-GA.xcframework.zip",
        remoteChecksum: "5ac3bb4e5ae54283c5bf2c396316eae8fd4413f8c905138ed1b2b4f123c1db3b"
    ),
    "3.2.0-GA": SDKRelease(
        remoteURL: "https://github.com/ancientcomputing/locallm/releases/download/v3.2.0-GA/LocalLMLabSDKRemote-3.2.0-GA.xcframework.zip",
        remoteChecksum: "9c21c713282204886b86d08953c9f9221368e11403c9eef2d1f606bdfd1fb587"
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
    name: "SecurityDemo",
    platforms: [.macOS("27.0")],          // RemoteModelProvider is @available(macOS 27)
    products: [
        // Vend the Remote binary as a library product so the XcodeGen .xcodeproj variant
        // (packaging/project.yml) can depend on it by name. `swift build` doesn't need this.
        .library(name: "LocalLMLabSDKRemote", targets: ["LocalLMLabSDKRemote"])
    ],
    dependencies: [
        .package(path: "../../Components")
    ],
    targets: [
        .binaryTarget(
            name: "LocalLMLabSDKRemote",
            url: sdk.remoteURL,
            checksum: sdk.remoteChecksum
        ),
        .executableTarget(
            name: "SecurityDemo",
            dependencies: [
                .product(name: "LocalLMLabSDKCore", package: "Components"),
                .product(name: "LocalLMLabSDKComponents", package: "Components"),
                "LocalLMLabSDKRemote",
            ],
            linkerSettings: [
                // Bare SwiftPM executables get no LC_RPATH; SwiftPM extracts the xcframework
                // slices next to the built binary. Same fix as code-buddy / components-demo.
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path"])
            ]
        )
    ]
)

// swift-tools-version: 6.0
import PackageDescription

// The LocalLM SDK as one Swift package, so you can add it from this repository's URL.
//
// In Xcode: File > Add Package Dependencies, paste https://github.com/ancientcomputing/locallm, choose
// "Branch" and type 3.2.0-GA, then pick the libraries your app uses. In a Package.swift:
//
//     .package(url: "https://github.com/ancientcomputing/locallm", branch: "3.2.0-GA")
//     .product(name: "LocalLMLabSDKCore", package: "locallm")
//
// What is in here:
//   - Four SDK libraries that ship prebuilt (Core, Inference, Remote, Claude). They are not stored in this repository.
//     Each is a zip on this release's GitHub release page, and the checksum below is the zip's fingerprint, so SwiftPM
//     refuses a file that is not exactly the one that was released.
//   - Three libraries that ship as source (Components, MCPAppsHost and Tools). They are the Swift files in the
//     Components/, MCPAppsHost/ and Tools/ folders of this repository.
//
// Adding the package downloads all four zips (about 16 MB) even if your app uses only Core; the libraries you
// don't pick are not linked into your app.
//
// A Swift package program (not an Xcode app project) also needs the runtime search path in the quickstart's
// manifest (docs/quickstart.md). An Xcode app project does not.
//
// The examples in examples/ do not use this file: each has its own Package.swift. When a release is re-published,
// its zips change and so do these checksums: update them here, in Components/Package.swift and in the examples
// (scripts/check-root-package.sh checks that this file and Components/Package.swift agree).

let release = "3.2.0-GA"
let releaseURL = "https://github.com/ancientcomputing/locallm/releases/download/v\(release)"

let package = Package(
    name: "LocalLM",
    platforms: [.macOS("26.0")],
    products: [
        .library(name: "LocalLMLabSDKCore", targets: ["LocalLMLabSDKCore"]),
        .library(name: "LocalLMLabSDKInference", targets: ["LocalLMLabSDKInference"]),
        .library(name: "LocalLMLabSDKRemote", targets: ["LocalLMLabSDKRemote"]),
        .library(name: "LocalLMLabSDKClaude", targets: ["LocalLMLabSDKClaude"]),
        .library(name: "LocalLMLabSDKComponents", targets: ["LocalLMLabSDKComponents"]),
        .library(name: "LocalLMLabSDKMCPAppsHost", targets: ["LocalLMLabSDKMCPAppsHost"]),
        .library(name: "LocalLMLabSDKTools", targets: ["LocalLMLabSDKTools"]),
    ],
    targets: [
        .binaryTarget(
            name: "LocalLMLabSDKCore",
            url: "\(releaseURL)/LocalLMLabSDKCore-\(release).xcframework.zip",
            checksum: "167af1457eb24853611e932962344719f7144a66b7626c82b1e5ca8c3b5e8fe1"
        ),
        .binaryTarget(
            name: "LocalLMLabSDKInference",
            url: "\(releaseURL)/LocalLMLabSDKInference-\(release).xcframework.zip",
            checksum: "4621946b8f1a0cc3d858c8c733740aa624fb39837b98d2fc4052b2927d4c6bde"
        ),
        .binaryTarget(
            name: "LocalLMLabSDKRemote",
            url: "\(releaseURL)/LocalLMLabSDKRemote-\(release).xcframework.zip",
            checksum: "ccc5bd178ecf230406844ddb2c1f9f3d038996b65545d569d6f3f4a936bc9d58"
        ),
        .binaryTarget(
            name: "LocalLMLabSDKClaude",
            url: "\(releaseURL)/LocalLMLabSDKClaude-\(release).xcframework.zip",
            checksum: "6343514156a6e2470495c6ad11c8c8d436e0aee5f2310d8d3b2d865d3291bf34"
        ),
        .target(
            name: "LocalLMLabSDKComponents",
            dependencies: ["LocalLMLabSDKCore"],
            path: "Components/Sources/LocalLMLabSDKComponents"
        ),
        .target(
            name: "LocalLMLabSDKMCPAppsHost",
            dependencies: ["LocalLMLabSDKCore"],
            path: "MCPAppsHost/Sources/LocalLMLabSDKMCPAppsHost"
        ),
        .target(
            name: "LocalLMLabSDKTools",
            dependencies: ["LocalLMLabSDKCore"],
            path: "Tools/Sources/LocalLMLabSDKTools"
        ),
    ]
)

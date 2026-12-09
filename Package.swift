// swift-tools-version: 6.0
import PackageDescription

// The LocalLM SDK as one Swift package, so you can add it from this repository's URL.
//
// In Xcode: File > Add Package Dependencies, paste https://github.com/ancientcomputing/locallm, choose
// "Branch" and type 3.1.0-RC, then pick the libraries your app uses. In a Package.swift:
//
//     .package(url: "https://github.com/ancientcomputing/locallm", branch: "3.1.0-RC")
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

let release = "3.1.0-RC"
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
            checksum: "67f7124442a0bf209f7a5c04c234cd5abac66072472be2b96c701323934b8d5b"
        ),
        .binaryTarget(
            name: "LocalLMLabSDKInference",
            url: "\(releaseURL)/LocalLMLabSDKInference-\(release).xcframework.zip",
            checksum: "71d667319b32549adee43ea6d6432eba6a0bdc7ff8b00118afd086173bb04085"
        ),
        .binaryTarget(
            name: "LocalLMLabSDKRemote",
            url: "\(releaseURL)/LocalLMLabSDKRemote-\(release).xcframework.zip",
            checksum: "c57506596a10eb1be5295ac434ffada0c41b0e79171a116b88e322672868117a"
        ),
        .binaryTarget(
            name: "LocalLMLabSDKClaude",
            url: "\(releaseURL)/LocalLMLabSDKClaude-\(release).xcframework.zip",
            checksum: "89e1ec7186aaf8dc7e418fb6b28905f12cee64b9a535913825b8f116e8773c66"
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

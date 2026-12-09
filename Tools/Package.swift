// swift-tools-version: 6.0
import PackageDescription

// LocalLMLabSDKTools — the open-source, Apache 2.0-licensed tools for the Mac's own apps: Calendar, Reminders,
// Contacts, Weather, Clock and Location, with option groups that add Apple's other fields only when a conversation
// needs them, and an API to add your own (README). Built on LocalLMLabSDKCore's public API only. Permissions,
// approvals and the approval pin stay in Core.
//
// No Core binary target of its own: it takes Core from ../Components, as MCPAppsHost does. Components already declares
// the `LocalLMLabSDKCore` binary target, and two packages declaring it is a hard SwiftPM error, so an app can use
// Components and the tools together. The Core version is Components' (its `knownSDKReleases`, LOCALLM_SDK_VERSION).
// Needs Core 3.1 or later: the tools use SystemPermissions, ToolStatusTextProviding and TargetResolvingTool.
let package = Package(
    name: "LocalLMLabSDKTools",
    platforms: [.macOS("26.0")],
    products: [
        .library(name: "LocalLMLabSDKTools", targets: ["LocalLMLabSDKTools"])
    ],
    dependencies: [
        .package(path: "../Components")
    ],
    targets: [
        .target(name: "LocalLMLabSDKTools", dependencies: [.product(name: "LocalLMLabSDKCore", package: "Components")]),
        .testTarget(name: "LocalLMLabSDKToolsTests", dependencies: ["LocalLMLabSDKTools"]),
    ]
)

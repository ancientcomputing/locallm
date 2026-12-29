# macOS Integration Checklist

Use this checklist for native `.app` work involving LocalLM SDK permissions, MCP OAuth, sandboxing, or distribution.

## Tool Authorization

- Every `lab.makeSession` with tools passes an `authorizer:`. With none, 3.0 refuses anything that may change data or send it out, silently (`DENIED: …` to the model, no error).
- An app with a UI: `ConfirmingToolAuthorizer(channel: presenter, hostTools: .ask(atOrAbove: .mutate, by: .user))` with a Components `ToolConfirmationPresenter`, and `.toolConfirmationSheet(presenter)` on the root view so the question can appear.
- MCP servers start untrusted: their tools count as changes until the user trusts the server (`lab.mcp.setTrust`); per-server approval is `lab.mcp.setToolApproval`.
- Test by running a turn that calls a writing tool and checking the result.

## Permissions And TCC

- Add every required Info.plist usage-description key for the connectors the app uses.
- Add the matching entitlements to the final signed app bundle.
- Calendar and Reminders both use the Calendar personal-information entitlement; do not invent a separate Reminders entitlement.
- Bare `swift run` is not a reliable test for permission-gated SwiftUI apps. Use a real signed `.app` path when testing TCC prompts.
- If changing sandbox status or permission setup after earlier local runs, consider whether stale TCC grants are hiding a missing prompt or entitlement issue.

## MCP OAuth

- Set `MCPOAuthFlow.redirectURI` to the app's own URL scheme before any MCP connection can start.
- Register that URL scheme in Info.plist.
- Route callbacks through `NSApplicationDelegate.application(_:open:)` and `MCPOAuthRedirectListener.shared.handleRedirect`.
- In SwiftUI apps, pair the AppDelegate callback path with `.handlesExternalEvents(matching: [])` on the `WindowGroup` to avoid extra windows opening on OAuth redirect.
- For manual OAuth-client setup instructions, make sure the external service is configured with this app's redirect URI, not a copied example scheme.

## App Sandbox

- Add `com.apple.security.app-sandbox` for Mac App Store style sandboxing.
- Add `com.apple.security.network.client` for MCP servers, online providers, model downloads, or anything else that reaches the network.
- Add `com.apple.security.network.server` if users sign in to MCP servers: the reply may come back to `http://127.0.0.1`. See `docs/mcp-guide.md`, "Edge and Chrome can warn when sign-in returns to your app".
- For user-selected folders, use security-scoped bookmarks in the app layer; `WorkspaceAccess` and `WorkspaceTools` operate once the app has a valid URL.
- Test sandboxed bookmark persistence with a stable signing identity when possible.

## Signing

- The final outer `.app` bundle signing pass must include the required entitlements. Signing only the inner executable is not enough.
- Use the example packaging scripts as the baseline for Developer ID, Apple Development, ad-hoc local builds, and Mac App Store variants.
- Xcode project runs for permission-gated examples generally need a signing identity; a free Apple Development identity is enough for local testing.
- Use Xcode 27 (via `xcode-select` or the expected `DEVELOPER_DIR`) — the SDK is built against macOS 27 SDK symbols.

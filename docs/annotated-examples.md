# Annotated example source

The full source of every reference app, with each line that calls the SDK marked by a
trailing comment. Everything unmarked is ordinary SwiftUI and Foundation, so the markers show
how little of each app is SDK code.

[`sdk-guide.md`](sdk-guide.md) explains the concepts step by step. This file is its companion:
each app shown whole. Two newer examples aren't here, because their source is short and commented where it matters:
[`model-chat`](../examples/model-chat/), the smallest chat app, and [`tool-options`](../examples/tool-options/), which adds
options to the built-in tools.

### The markers

| Marker | What it marks | Used in |
|---|---|---|
| `// ← SDK` | Core | every example |
| `// ← SDK (Inference)` | the MLX runtime, for local open-weight models | `code-buddy`, `repo-qa-local`, `workspace-buddy-local`, `os-matrix`, `aiql`, `vistanova`, `mlx-control-room`, `mcp-chat` |
| `// ← SDK (Remote)` | online providers | `model-switch`, `security-demo` |
| `// ← SDK (MCPAppsHost)` | showing an MCP server's interactive views | `mcp-chat` |
| `// ← Components` | the prebuilt SwiftUI views | `components-demo`, `components-updates-demo`, `mcp-chat`, `model-switch`, `security-demo` |
| `// ← SDK (Path A)` | Core's ready-made tools | `plate-today-tools`, `repo-qa` |

A few markers add a short note in brackets, such as `// ← SDK (type)` for a line that only names
an SDK type.

The markers are comments, not bold text, because GitHub doesn't format text inside code blocks.
A comment also still makes sense in the real `.swift` file.

### Two ways to give the model tools

`plate-today` and `plate-today-tools` are the same app built two ways, so read them back to back:

- **`plate-today` (Path B)** writes its own `Tool` adapters.
- **`plate-today-tools` (Path A)** uses Core's ready-made tools.

[`sdk-guide.md`, "Two paths to tool-calling"](sdk-guide.md#two-paths-to-tool-calling-ready-made-tools-or-write-your-own)
explains the two paths.

`repo-qa` is Path A on its own: a small command-line tool that uses `MCPTool` with an MCP server
that needs no sign-in. Compare `plate-today-tools`, whose Todoist server needs an OAuth sign-in.

### Who decides whether a tool call runs (SDK 3.0)

Since 3.0, a session made with `lab.makeSession` and no `authorizer:` fails closed: reads run, and anything that may
change data or send it out is refused (`DENIED: …`, which the model reads). Every example whose tools write, or call an
MCP server's tools (unrated, so they count as changes), says how calls are decided:

| Example | Authorizer | Why |
|---|---|---|
| `code-buddy`, `repo-qa-local`, `aiql` | `AllowingToolAuthorizer()` | a command-line tool or a fixed pipeline, with no one to ask |
| `plate-today`, `plate-today-tools` | `AllowingToolAuthorizer()` | a one-shot summary whose tools only read, with no one to ask |
| `workspace-buddy-local` | `ConfirmingToolAuthorizer` with a small alert channel | writes and edits ask first; reads run |
| `security-demo` | `ConfirmingToolAuthorizer` with Components' `ToolConfirmationPresenter` | the Security panel decides which calls ask; with nothing set to confirm, every call runs |
| `mcp-chat` | `ConfirmingToolAuthorizer` with `ToolConfirmationPresenter` | per-server trust and approval; a changed MCP App widget is asked about again |
| `vistanova` | `ConfirmingToolAuthorizer` whose policy allows only `tavily_search` | the user typing a query is the consent; any other tool is refused |

`os-matrix`, `model-switch` and `mlx-control-room` pass none: their tools only read, or they have none. `repo-qa` and `workspace-buddy` build Apple's `LanguageModelSession(tools:)` directly, so the SDK's
authorizer isn't involved. [The tool authorizer](tool-authorizer.md) explains the three ready-made authorizers.

## How much code is this, really?

Most of the reference apps are here in full. The longer ones are excerpts, and say so; the counts below are for the whole app. "Code" is non-blank,
non-comment lines; these examples are commented far more heavily than production code, so the
"with comments" column roughly doubles it.

| Example | Code | With comments | In one line |
|---|--:|--:|---|
| [`repo-qa`](#examplesrepo-qa) | 66 | 115 | Apple's on-device model calling a real MCP server's tools, built from its live schema — no `Arguments` structs |
| [`os-matrix`](#examplesos-matrix) | 74 | 97 | one binary that runs on macOS 26 **and** 27, model families gated by OS at registration |
| [`repo-qa-local`](#examplesrepo-qa-local) | 97 | 144 | `repo-qa` again, but the answer comes from a downloaded open-weight MLX model, **pinned** to a reviewed commit (the model layer) |
| [`components-demo`](#examplescomponents-demo) | 141 | 189 | a working "add / manage MCP servers" screen from prebuilt `Components` views, no MCP UI written |
| [`plate-today-tools`](#examplesplate-today-tools) | 160 | 254 | Calendar + Reminders + Todoist (OAuth MCP) → a spoken-language day summary, on Core's ready-made tools |
| [`workspace-buddy`](#examplesworkspace-buddy) | 173 | 227 | sandboxed AI edits to a user-picked folder, on-device model, a security-scoped bookmark that survives relaunch |
| [`workspace-buddy-local`](#examplesworkspace-buddy-local) | 270 | 353 | `workspace-buddy` + a downloaded MLX model, running **inside** the App Sandbox, streaming its answer |
| [`plate-today`](#examplesplate-today) | 280 | 450 | the same day summary as `plate-today-tools`, built with hand-written `Tool` adapters (Path B) |
| [`model-switch`](#examplesmodel-switch) | 328 | 415 | GPT / Claude online / OpenRouter + on-device, one chat call site, provider-run web search + citations (4 files) |
| [`security-demo`](#examplessecurity-demo) | 432 | 588 | a "Security" panel → `limited(toMaxImpact:)` (which tools) + `ConfirmingToolAuthorizer` (whether they ask), a frontier model against Calendar + Todoist MCP (7 files) |
| [`code-buddy`](#examplescode-buddy) | 315 | 418 | a CLI coding agent: two models with routing, workspace + host `Process` tools, MCP, a persistent REPL session (2 files) |
| [`aiql`](#examplesaiql) | 403 | 515 | a plain-English request → one read-only SQL `SELECT` over an MCP dataset → the CSV you asked for, sandboxed SwiftUI, zero fabricated values; a pinned default model and a trust policy for the free-text picker |
| [`vistanova`](#examplesvistanova) | 940 | 1,313 | a tiny local search engine: web search through a Tavily MCP server on one local model, summaries from a **pinned** MLX model on another; defends against a model that skips the tool call (7 files) |
| [`mcp-chat`](#examplesmcp-chat) | 948 | 1,149 | a chat with a local model where an MCP server's own interactive view (Todoist's task list) shows up under the tool call: the conversation is `hostTranscript`, the view is `MCPAppsHost` (4 files, views excerpted) |
| [`components-updates-demo`](#examplescomponents-updates-demo) | 158 | 182 | the `Components` model **onboarding**, **update** and **versions** views, driven by simulated sources so every state is reachable |
| [`mlx-control-room`](#examplesmlx-control-room) | 1,431 | 1,806 | every MLX knob with a gauge, plus the supply-chain flow made visible: validate, download, **pin**, update, roll back, clean up (excerpted; UI omitted) |

The SDK-specific part of each — the lines carrying a `// ← SDK` marker — is a few dozen at most
(`mcp-chat`, whose conversation UI *is* the SDK's chat history, is the exception), and each
section's **Tally** breaks that down. The rest is ordinary SwiftUI, Foundation, and
argument parsing.

## `examples/plate-today`

*`Sources/PlateToday/PlateTodayApp.swift` — 232 lines of code (388 with comments).*

A Mac app that answers *what's on my plate today?*: it reads today's Calendar events, open Reminders and Todoist tasks, and has Apple's on-device model write one short summary of your day. It uses `Core` directly: Calendar/Reminders connectors (plus opt-in Location and Contacts tools), the MCP client, Keychain-backed OAuth
— no `Components` involved. This is "Path B" — a hand-written `Tool` adapter per connector; see
[`plate-today-tools`](#examplesplate-today-tools)
below for the same app rebuilt on Core's ready-made "Path A" `Tool`s instead.

```swift
// "What's on my plate today" — v1: Todoist (via Core's MCP client) + Calendar + Reminders (also
// via Core, through CalendarAccess/RemindersAccess — see below). Linear is a planned v2 addition,
// deliberately deferred.
//
// SwiftUI app shape (not a bare CLI): launch -> request Calendar/Reminders/Todoist access on
// first run -> pull + synthesize -> show result -> Done closes the app. Packaged as a real signed
// .app bundle by build-and-sign.sh, with the same signing discipline LocalLM Lab's own release
// tooling uses, since a bare SwiftPM executable can't get TCC grants (no Info.plist/usage-
// description strings, no code signing) -- confirmed the hard way in the CLI-only version of this
// app.

import Foundation
import FoundationModels
import LocalLMLabSDKCore                                              // ← SDK
import SwiftUI

// MARK: - Calendar tool (via Core's CalendarAccess connector)

struct TodaysEventsTool: Tool {
    let name = "getTodaysCalendarEvents"
    let description = "Retrieve the user's calendar events for today"

    // Zero-property Arguments is valid and correct for a no-input tool (proven by Core's
    // ClockTool) -- an earlier "unused placeholder" field here was a fragile workaround that
    // actively caused decode failures: FoundationModels sometimes calls a tool with genuinely
    // empty generated content when no argument makes sense, and a required-but-unused field then
    // fails to decode from that empty content.
    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        let access = await CalendarAccess.requestAccess()             // ← SDK
        guard access.granted else { return access.error ?? "Calendar access not granted." }

        // upcomingEvents(days:) is "from now through the next N days," not "all of today
        // including anything already past" — CalendarAccess's own semantics, shared with
        // LocalLM Lab itself, rather than plate-today inventing its own start-of-day window.
        let events = CalendarAccess.upcomingEvents(days: 1)           // ← SDK
        if events.isEmpty { return "No upcoming calendar events today." }
        return events.map { "- \($0.title) (\($0.start))" }.joined(separator: "\n")
    }
}

// MARK: - Reminders tool (via Core's RemindersAccess connector)

struct TodaysRemindersTool: Tool {
    let name = "getTodaysReminders"
    let description = "Retrieve the user's incomplete reminders due today"

    // Zero-property Arguments is valid and correct for a no-input tool (proven by Core's
    // ClockTool) -- an earlier "unused placeholder" field here was a fragile workaround that
    // actively caused decode failures: FoundationModels sometimes calls a tool with genuinely
    // empty generated content when no argument makes sense, and a required-but-unused field then
    // fails to decode from that empty content.
    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        let access = await RemindersAccess.requestAccess()            // ← SDK
        guard access.granted else { return access.error ?? "Reminders access not granted." }

        let reminders = await RemindersAccess.upcomingReminders(days: 1)  // ← SDK
        if reminders.isEmpty { return "No upcoming reminders due today." }
        return reminders.map { "- \($0.title)" }.joined(separator: "\n")
    }
}

// MARK: - Location tool (via Core's LocationAccess connector)

#if PLATETODAY_INCLUDE_LOCATION_WEATHER
// Not shipped as part of Core (unlike ClockTool/WeatherTool) because LocationAccess itself, and
// therefore this wrapper, is a permission-gated connector — same "app decides how to expose it"
// reasoning as TodoistTasksTool below. Mirrors LocalLM Lab's own LocationTool.
//
// Build-time opt-in, default off — see Package.swift's PLATETODAY_INCLUDE_LOCATION_WEATHER
// comment for why (Location Services flakiness + tccutil's Location reset limitation).
struct TodaysLocationTool: Tool {
    let name = "getCurrentLocation"
    let description = "Returns the user's current one-shot location (place name, if available) — useful as input to the weather tool."

    // Zero-property Arguments is valid and correct for a no-input tool (proven by Core's
    // ClockTool) -- an earlier "unused placeholder" field here was a fragile workaround that
    // actively caused decode failures: FoundationModels sometimes calls a tool with genuinely
    // empty generated content when no argument makes sense, and a required-but-unused field then
    // fails to decode from that empty content.
    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        let access = await SystemPermissions.requestAccess(.location)        // ← SDK
        guard access.granted else { return access.error ?? "Location access not granted." }

        guard let location = await LocationAccess.shared.currentLocation() else {  // ← SDK
            return "Error: could not get a location fix."
        }
        let place = location.placeName ?? "latitude \(location.latitude), longitude \(location.longitude)"
        // Surface accuracy rather than discarding it — a desktop Mac with no GPS estimates
        // location from network/Wi-Fi positioning, which can be off by tens of kilometers (or
        // land in the wrong city entirely). Silently presenting that as a precise fix is
        // actively misleading; telling the model the margin lets it hedge appropriately
        // ("approximately") instead of stating a wrong city as fact.
        return "\(place) (±\(Int(location.horizontalAccuracyMeters))m accuracy — this is a network-based estimate, not GPS, and may be inaccurate on a desktop Mac)"
    }
}
#endif

// MARK: - Contacts tool (via Core's ContactsAccess connector)

#if PLATETODAY_INCLUDE_CONTACTS
// Same "not shipped as part of Core, permission-gated so the app decides how to expose it"
// reasoning as TodaysLocationTool above. Mirrors LocalLM Lab's own SearchContactsTool — same
// name, description, and read-only guarantee, minus that tool's socket round-trip to a separate
// process (plate-today is single-process, so it calls ContactsAccess directly).
//
// Build-time opt-in, default off — unlike Calendar/Reminders, Contacts isn't part of plate-
// today's actual "what's on my plate today" narrative (there's no daily contacts digest), so it
// only makes sense as an on-demand lookup the model reaches for if a person's name comes up
// (e.g. enriching a calendar event's attendee) — not something to prompt for unconditionally.
// Also avoids an extra TCC prompt for anyone just trying the default build.
struct SearchContactsTool: Tool {
    let name = "searchContacts"
    let description = "Searches the user's Contacts by name and returns matching contacts — name, organization, phone numbers, and email addresses. Only call this when the user is explicitly asking to look up, find, or search for a person in their Contacts, or when enriching a calendar/reminder item that names a specific person. Read-only; cannot create, modify, or delete contacts."

    @Generable
    struct Arguments {
        @Guide(description: "The name (or partial name) to search for, e.g. \"Jane\" or \"Jane Smith\".")
        var query: String
    }

    func call(arguments: Arguments) async throws -> String {
        let access = await SystemPermissions.requestAccess(.contacts)        // ← SDK
        guard access.granted else { return access.error ?? "Contacts access not granted." }

        let matches = ContactsAccess.search(query: arguments.query, limit: 10)  // ← SDK
        if matches.isEmpty { return "No contacts found matching \"\(arguments.query)\"." }
        return matches.map { contact in
            var line = "- \(contact.name)"
            if let org = contact.organization, !org.isEmpty { line += " (\(org))" }
            if !contact.phoneNumbers.isEmpty { line += " — phone: \(contact.phoneNumbers.joined(separator: ", "))" }
            if !contact.emails.isEmpty { line += " — email: \(contact.emails.joined(separator: ", "))" }
            return line
        }.joined(separator: "\n")
    }
}
#endif

// MARK: - Todoist tool (via Core's MCP client)

struct TodoistTasksTool: Tool {
    let name = "getTodoistTasksDueToday"
    let description = "Retrieve the user's Todoist tasks due today"
    let manager: MCPServerManager                                     // ← SDK (type)
    let serverURL: URL

    // Zero-property Arguments is valid and correct for a no-input tool (proven by Core's
    // ClockTool) -- an earlier "unused placeholder" field here was a fragile workaround that
    // actively caused decode failures: FoundationModels sometimes calls a tool with genuinely
    // empty generated content when no argument makes sense, and a required-but-unused field then
    // fails to decode from that empty content.
    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        let connectResult = await manager.addServer(url: serverURL, displayName: "Todoist")  // ← SDK
        switch connectResult {
        case .failure(let error):
            return "Could not connect to Todoist MCP server: \(error)"
        case .success(let state):
            guard let tool = state.tools.first(where: { $0.name == "find-tasks-by-date" }) else {
                return "Connected to Todoist, but find-tasks-by-date wasn't found among: \(state.tools.map(\.name).joined(separator: ", "))"
            }
            // exclude-overdue so this tool's output actually matches its name/description
            // ("due today") rather than silently also including overdue tasks, which is
            // find-tasks-by-date's own default (overdueOption: "include-overdue").
            let result = await manager.callTool(                      // ← SDK
                server: state.id, tool: tool.name,
                arguments: ["startDate": .string("today"), "overdueOption": .string("exclude-overdue")]  // ← SDK (MCPValue)
            )
            switch result {
            case .success(let toolResult): return toolResult.renderedForModel   // ← SDK (MCPToolResult, since beta.4)
            case .failure(let error): return "Todoist tool call failed: \(error)"
            }
        }
    }
}

// MARK: - View model driving the launch -> fetch -> show -> Done flow

@available(macOS 26.0, *)
@MainActor
final class PlateTodayModel: ObservableObject {
    enum State {
        case idle
        case fetching
        case ready(String)
        case failed(String)
    }

    @Published private(set) var state: State = .idle

    /// Whether a sign-in reply comes back through platetoday://, which some browsers warn about.
    @Published private(set) var signInUsesAppLink = false

    private let signInReplies = SignInReplyListener()
    private let manager = MCPServerManager()                          // ← SDK
    private let todoistURL = URL(string: ProcessInfo.processInfo.environment["TODOIST_MCP_URL"] ?? "https://ai.todoist.net/mcp")!

    func start() {
        guard case .idle = state else { return }
        state = .fetching
        Task { await fetch() }
    }

    // Called from the Done button, before the app terminates — this is a dev/demo app, not
    // something meant to accumulate standing Todoist access across runs, so each run's grant is
    // wiped rather than persisted. removeServer(_:) already clears both the OAuth and PAT
    // Keychain entries for a server, so reusing it here covers both without duplicating that logic.
    func cleanUpBeforeQuit() {
        manager.removeServer(MCPServerID(rawValue: todoistURL.absoluteString))  // ← SDK
    }

    private func fetch() async {
        let model = SystemLanguageModel.default
        guard case .available = model.availability else {
            state = .failed("On-device model unavailable: \(model.availability)")
            return
        }

        var tools: [any Tool] = [
            ClockTool(),                                              // ← SDK
            TodaysEventsTool(),
            TodaysRemindersTool(),
        ]
        // What to check and what to summarize both build up from the same set of conditionally
        // included pieces, rather than four separately-written prompt strings for every
        // Todoist x Location/Weather combination — that combinatorial duplication is exactly what
        // the previous two-prompt version (Location/Weather on/off only) was one flag away from
        // needing.
        var checks = ["the current time", "calendar events", "reminders"]
        var summarizeNote = ""
        #if PLATETODAY_INCLUDE_TODOIST
        // Take Todoist's sign-in reply at http://127.0.0.1. If that isn't allowed (a sandboxed build without the
        // network.server entitlement), the platetoday:// link set in PlateTodayApp.init() stays in use.
        do { try await signInReplies.start() } catch { signInUsesAppLink = true }
        tools.append(TodoistTasksTool(manager: manager, serverURL: todoistURL))
        checks.append("Todoist tasks")
        #endif
        #if PLATETODAY_INCLUDE_LOCATION_WEATHER
        tools.append(TodaysLocationTool())
        tools.append(WeatherTool())                                   // ← SDK
        checks.append("the user's current location and today's weather there (getCurrentLocation, then getWeather with that place)")
        summarizeNote = ", including the weather"
        #endif
        #if PLATETODAY_INCLUDE_CONTACTS
        // Deliberately not added to `checks` — this is an on-demand enrichment tool (see
        // SearchContactsTool's own description), not a fourth thing to unconditionally check
        // every run the way calendar/reminders/Todoist are.
        tools.append(SearchContactsTool())
        #endif
        let prompt = """
        What's on my plate today? Check \(checks.joined(separator: ", ")). Summarize my day in a \
        friendly, concise way\(summarizeNote).
        """
        // The session comes from the SDK, so every tool call passes an authorizer. In 3.0 a session with none refuses
        // anything that may change data. These tools only read, and this one-shot summary has no place to ask the user,
        // so it passes AllowingToolAuthorizer(). An app whose tools change data passes ConfirmingToolAuthorizer instead
        // (docs/tool-authorizer.md). Handing the tools to Apple's LanguageModelSession(tools:) would skip the authorizer.
        let lab = LocalLMLab(configuration: .init(providers: [SystemModelProvider()]))  // ← SDK
        lab.models.route(.chat, to: .system)                                            // ← SDK

        do {
            let session = try lab.makeSession(route: .chat, tools: tools, authorizer: AllowingToolAuthorizer())  // ← SDK
            state = .ready(try await session.respond(to: prompt))
        } catch {
            state = .failed(await GenerationErrorDescription.describe(error))  // ← SDK
        }
    }
}

extension RouteName {   // ← SDK
    static let chat: RouteName = "chat"   // a route is just a name; lab.models.route(.chat, to: .system) points it at Apple's model
}

// MARK: - UI

@available(macOS 26.0, *)
struct ContentView: View {
    @ObservedObject var model: PlateTodayModel

    var body: some View {
        VStack(spacing: 20) {
            Text("What's on my plate today?")
                .font(.title2).bold()

            switch model.state {
            case .idle:
                ProgressView()
            case .fetching:
                ProgressView("Checking your calendar, reminders, and Todoist…")
                #if PLATETODAY_INCLUDE_TODOIST
                // Edge and Chrome 159 and later can warn when a sign-in comes back through an app link
                // (docs/mcp-guide.md, "Edge and Chrome can warn when sign-in returns to your app").
                if model.signInUsesAppLink {
                    Text("Signing in to Todoist? If your browser says the information is not secure, check that the address starts with platetoday:// and click Send anyway. It only opens this app.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                #endif
            case .ready(let summary):
                ScrollView {
                    Text(summary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }
            case .failed(let message):
                Text(message)
                    .foregroundStyle(.red)
                    .padding()
            }

            Spacer()

            Button("Done") {
                model.cleanUpBeforeQuit()
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut(.defaultAction)
        }
        .padding(24)
        // Height only, not width — a full day's summary (calendar + reminders + Todoist,
        // optionally weather) can run well past the original fixed 360pt, and the ScrollView
        // above only helps once the window itself is tall enough to be worth scrolling within.
        // Width stays fixed; this is a single-column text summary, not a layout that benefits
        // from stretching wider.
        .frame(minWidth: 420, idealWidth: 420, maxWidth: 420, minHeight: 360, idealHeight: 360, maxHeight: .infinity)
        .onAppear { model.start() }
    }
}

// The way back for a sign-in when SignInReplyListener can't run.
// Handles platetoday://oauth/callback here rather than via SwiftUI's .onOpenURL —
// WindowGroup treats an open-URL event as a request for a new scene instance and spins up a
// second window for it (confirmed live: signing in to Todoist brought back a second "Plate
// Today" window instead of returning to the original one). NSApplicationDelegate gets the same
// Apple Event without SwiftUI creating anything — same fix LocalLM Lab's own main window
// already uses for this exact problem.
@available(macOS 26.0, *)
private final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "platetoday" {
            MCPOAuthRedirectListener.shared.handleRedirect(url)        // ← SDK
        }
    }
}

@available(macOS 26.0, *)
@main
struct PlateTodayApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = PlateTodayModel()

    init() {
        // The fallback: SignInReplyListener replaces this with an http://127.0.0.1 address when it can.
        // Distinct from LocalLM Lab's own "locallmlab" scheme so the two apps' OAuth callbacks
        // don't collide if both are installed on the same Mac — see Info.plist's CFBundleURLTypes
        // for the matching registration.
        MCPOAuthFlow.redirectURI = "platetoday://oauth/callback"       // ← SDK
    }

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
        // .contentMinSize, not .contentSize: the latter continuously ties the window's size to
        // content's *ideal* size on every re-layout, which fights a user's manual resize — every
        // drag would just get snapped back. .contentMinSize only imposes a floor (from
        // ContentView's own minHeight above), leaving the user's own resize as the real source of
        // truth for how tall the window can grow. Same reasoning as LocalLM Lab's own main
        // windows.
        .windowResizability(.contentMinSize)
        // Without this, WindowGroup matches every external event by default and ALSO opens a new
        // scene for the same platetoday:// callback AppDelegate already handles above — matching
        // nothing here makes AppDelegate the only handler, same as LocalLM Lab's own app.
        .handlesExternalEvents(matching: [])
    }
}
```

*`Sources/PlateToday/SignInReplyListener.swift` — 48 lines of code (62 with comments).* It takes Todoist's sign-in reply at
`http://127.0.0.1`, so Edge and Chrome don't show [their "not secure" warning](mcp-guide.md#edge-and-chrome-can-warn-when-sign-in-returns-to-your-app).

```swift
// Receives a sign-in reply on this Mac, at http://127.0.0.1, instead of through the app's own platetoday:// link.
//
// Edge and Chrome 159 and later can show "The information you're about to submit is not secure" when a server's sign-in
// page sends the user on to an app link. They don't for 127.0.0.1. Copy this file into your own app if you want the same:
// docs/mcp-guide.md, "Edge and Chrome can warn when sign-in returns to your app".
//
// A sandboxed app needs the com.apple.security.network.server entitlement. Without it, start() throws and the app link
// stays in use.

import AppKit
import LocalLMLabSDKCore                                               // ← SDK
import Network

@available(macOS 26.0, *)
@MainActor
final class SignInReplyListener {
    private var listener: NWListener?

    /// Starts listening, then points the SDK's sign-in at this address. Await it before the first MCP connection.
    func start() async throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)   // only this Mac can connect
        let listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { Self.answer($0) }
        let states = AsyncStream<NWListener.State> { continuation in
            listener.stateUpdateHandler = { continuation.yield($0) }
        }
        listener.start(queue: .main)
        waiting: for await state in states {
            switch state {
            case .ready: break waiting
            case .failed(let error), .waiting(let error):
                listener.cancel()
                throw error
            default: continue
            }
        }
        guard let port = listener.port else { throw CancellationError() }
        self.listener = listener
        MCPOAuthFlow.redirectURI = "http://127.0.0.1:\(port.rawValue)/callback" // ← SDK
    }

    /// The browser asks for "GET /callback?code=…&state=… HTTP/1.1". Anything else gets a 404.
    private nonisolated static func answer(_ connection: NWConnection) {
        connection.start(queue: .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16 * 1024) { data, _, _, _ in
            let request = String(decoding: data ?? Data(), as: UTF8.self)
            let words = request.prefix { $0 != "\r\n" }.split(separator: " ")
            let isReply = words.count > 1 && words[0] == "GET" && words[1].hasPrefix("/callback?")
            if isReply, let url = URL(string: "http://127.0.0.1\(words[1])") {
                Task { @MainActor in
                    MCPOAuthRedirectListener.shared.handleRedirect(url)   // ← SDK: ignores a reply it isn't waiting for
                    NSApplication.shared.activate()
                }
            }
            let page = isReply ? "Done. You can close this tab and go back to Plate Today." : ""
            let head = "HTTP/1.1 \(isReply ? "200 OK" : "404 Not Found")\r\nContent-Type: text/plain; charset=utf-8\r\n"
                + "Content-Length: \(page.utf8.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
            connection.send(content: Data((head + page).utf8), completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}
```

**Tally**: of 280 lines of actual code (excluding comments/blank lines), 24 touch the SDK directly
(marked above) — everything else is ordinary SwiftUI state/view code and FoundationModels session
setup that would look the same regardless of where the tools' data comes from.

## `examples/plate-today-tools`

*`Sources/PlateTodayTools/PlateTodayToolsApp.swift` — 160 lines of code (254 with comments) — 72 fewer lines of code than `plate-today`'s app file.*

The same app as `plate-today` above: the same window, the same three sources and the same summary of your day. It is the Path A twin, rebuilt on Core's
ready-made FoundationModels Tools ([`sdk-guide.md`, "Two paths to tool-calling"](sdk-guide.md#two-paths-to-tool-calling-ready-made-tools-or-write-your-own)) instead of hand-writing a `Tool` struct
per connector. Marked the same way, plus `// ← SDK (Path A)` specifically on lines that only exist
*because* a ready-made Tool replaces what used to be a whole hand-written struct — diff this
against the section above to see the two approaches side by side.

```swift
// "What's on my plate today" — Tools edition. The exact same app as examples/plate-today (same
// UI, same prompt, same connectors), rebuilt on Core's ready-made FoundationModels Tools instead
// of hand-writing a Tool struct per connector. Diff this file against plate-today's
// PlateTodayApp.swift to see the "Path A vs Path B" difference described in
// docs/sdk-guide.md ("Two paths to tool-calling") in actual code, not just prose — every place the two files
// diverge is called out below with a `DIFF FROM plate-today:` comment.
//
// SwiftUI app shape (not a bare CLI): launch -> request Calendar/Reminders/Todoist access on
// first run -> pull + synthesize -> show result -> Done closes the app. Packaged as a real signed
// .app bundle by build-and-sign.sh, same signing discipline as plate-today, for the same reason:
// a bare SwiftPM executable can't get TCC grants (no Info.plist/usage-description strings, no
// code signing).

import Foundation
import FoundationModels
import LocalLMLabSDKCore                                              // ← SDK
import SwiftUI

// MARK: - Calendar, Reminders, Location, Contacts tools

// DIFF FROM plate-today: no TodaysEventsTool/TodaysRemindersTool/TodaysLocationTool/

// MARK: - View model driving the launch -> fetch -> show -> Done flow

@available(macOS 26.0, *)
@MainActor
final class PlateTodayToolsModel: ObservableObject {
    enum State {
        case idle
        case fetching
        case ready(String)
        case failed(String)
    }

    @Published private(set) var state: State = .idle

    private let manager = MCPServerManager()                          // ← SDK
    private let todoistURL = URL(string: ProcessInfo.processInfo.environment["TODOIST_MCP_URL"] ?? "https://ai.todoist.net/mcp")!

    func start() {
        guard case .idle = state else { return }
        state = .fetching
        Task { await fetch() }
    }

    // Identical to plate-today's cleanUpBeforeQuit() — MCPServerManager/removeServer(_:) don't
    // change between Path A and Path B, only how the resulting tool gets built (see
    // buildTodoistTool below).
    func cleanUpBeforeQuit() {
        manager.removeServer(MCPServerID(rawValue: todoistURL.absoluteString))  // ← SDK
    }

    // DIFF FROM plate-today: request access up front, before any Tool exists — see this file's
    // top-of-file comment for why Path A's ready-made Tools need this instead of requesting
    // lazily inside call(). SystemPermissions.requestAccess(_:) is the same unified facade
    // docs/sdk-guide.md ("Connectors")'s first example uses; CalendarAccess/RemindersAccess also
    // expose their own .requestAccess() directly, used interchangeably here just to show both
    // spellings work.
    private func requestConnectorAccess() async -> String? {
        let calendarAccess = await CalendarAccess.requestAccess()      // ← SDK
        guard calendarAccess.granted else { return calendarAccess.error ?? "Calendar access not granted." }
        let remindersAccess = await RemindersAccess.requestAccess()    // ← SDK
        guard remindersAccess.granted else { return remindersAccess.error ?? "Reminders access not granted." }
        #if PLATETODAYTOOLS_INCLUDE_LOCATION_WEATHER
        let locationAccess = await SystemPermissions.requestAccess(.location) // ← SDK
        guard locationAccess.granted else { return locationAccess.error ?? "Location access not granted." }
        #endif
        #if PLATETODAYTOOLS_INCLUDE_CONTACTS
        let contactsAccess = await SystemPermissions.requestAccess(.contacts) // ← SDK
        guard contactsAccess.granted else { return contactsAccess.error ?? "Contacts access not granted." }
        #endif
        return nil
    }

    // DIFF FROM plate-today's TodoistTasksTool: that hand-written tool pinned specific
    // arguments on every call (startDate: "today", overdueOption: "exclude-overdue") regardless
    // of what the model asked for, and gave the tool its own curated name/description
    // ("getTodoistTasksDueToday") independent of the real server. MCPTool exposes the tool
    // exactly as Todoist's own server defines it — real name ("find-tasks-by-date"), real
    // description, real full argument schema (built at runtime from the server's JSON Schema via
    // FoundationModels' DynamicGenerationSchema) — and leaves every argument, including
    // overdueOption, up to the model. That's a real tradeoff, not just less code: Path A here
    // gives up the "always exclude overdue" guarantee plate-today pins by construction, in
    // exchange for zero hand-maintained argument-shaping code. The prompt below asks explicitly
    // for "excluding anything overdue" to compensate — a instructions-level fix, not a
    // code-level one, since nothing here can force the model's argument choice the way pinning
    // it in Swift did.
    private func buildTodoistTool() async -> (any Tool)? {
        let connectResult = await manager.addServer(url: todoistURL, displayName: "Todoist")  // ← SDK
        guard case .success(let state) = connectResult else { return nil }
        guard let descriptor = state.tools.first(where: { $0.name == "find-tasks-by-date" }) else { return nil }
        return try? MCPTool(descriptor: descriptor, manager: manager)  // ← SDK (Path A)
    }

    private func fetch() async {
        let model = SystemLanguageModel.default
        guard case .available = model.availability else {
            state = .failed("On-device model unavailable: \(model.availability)")
            return
        }

        if let accessError = await requestConnectorAccess() {
            state = .failed(accessError)
            return
        }

        // DIFF FROM plate-today: GetUpcomingEventsTool()/GetUpcomingRemindersTool() straight from
        // Core, no local struct definitions above to instantiate instead.
        var tools: [any Tool] = [
            ClockTool(),                                              // ← SDK
            GetUpcomingEventsTool(),                                  // ← SDK (Path A)
            GetUpcomingRemindersTool(),                               // ← SDK (Path A)
        ]
        var checks = ["the current time", "calendar events", "reminders"]
        var summarizeNote = ""
        #if PLATETODAYTOOLS_INCLUDE_TODOIST
        if let todoistTool = await buildTodoistTool() {
            tools.append(todoistTool)
            checks.append("Todoist tasks due today, excluding anything overdue")
        }
        #endif
        #if PLATETODAYTOOLS_INCLUDE_LOCATION_WEATHER
        tools.append(GetCurrentLocationTool())                        // ← SDK (Path A)
        tools.append(WeatherTool())                                   // ← SDK
        checks.append("the user's current location and today's weather there (getCurrentLocation, then getWeather with that place)")
        summarizeNote = ", including the weather"
        #endif
        #if PLATETODAYTOOLS_INCLUDE_CONTACTS
        tools.append(SearchContactsTool())                            // ← SDK (Path A)
        #endif
        let prompt = """
        What's on my plate today? Check \(checks.joined(separator: ", ")). Summarize my day in a \
        friendly, concise way\(summarizeNote).
        """
        // The session comes from the SDK, so every tool call passes an authorizer. In 3.0 a
        // session with none refuses anything that may change data. These tools only read, and this one-shot summary
        // has no place to ask the user, so it passes AllowingToolAuthorizer(). An app whose tools change data passes
        // ConfirmingToolAuthorizer instead (docs/tool-authorizer.md). Handing the tools to Apple's
        // LanguageModelSession(tools:) would skip the authorizer altogether.
        let lab = LocalLMLab(configuration: .init(providers: [SystemModelProvider()]))  // ← SDK
        lab.models.route(.chat, to: .system)                                            // ← SDK

        do {
            let session = try lab.makeSession(route: .chat, tools: tools, authorizer: AllowingToolAuthorizer())  // ← SDK
            state = .ready(try await session.respond(to: prompt))
        } catch {
            state = .failed(await GenerationErrorDescription.describe(error))  // ← SDK
        }
    }
}

extension RouteName {   // ← SDK
    static let chat: RouteName = "chat"   // a route is just a name; lab.models.route(.chat, to: .system) points it at Apple's model
}

```

**Tally**: essentially the same line count as plate-today's app file for UI/plumbing, but 134 fewer
lines overall (72 fewer lines of code) — every hand-written `Tool` struct plate-today needed for Calendar/Reminders/
Location/Contacts is gone, replaced by a single `Core` type each. The MCP integration keeps the
same line count either way (`MCPTool(descriptor:manager:)` vs. a hand-written `TodoistTasksTool`
struct), but trades pinned arguments for a raw, server-defined tool surface — see the
`buildTodoistTool()` comment above.

## `examples/repo-qa`

*`Sources/RepoQA/main.swift` — 66 lines of code (115 with comments) — the smallest SDK program here.*

A command-line tool that answers a question about a GitHub repository from that repository's own documentation, looked up through [Deepwiki](https://deepwiki.com)'s MCP server by Apple's on-device model. Its shape is deliberately different from the two above: no signed GUI `.app`, because MCP
touches nothing TCC-gated, so there's no permission prompt to need a real bundle for. Builds an
`MCPTool` for every tool a server offers, in a loop, entirely from that server's own live schema.

```swift
// Repo Q&A — a third reference app, deliberately different in shape from plate-today/
// plate-today-tools: a plain command-line tool, not a signed GUI .app. Where plate-today
// demonstrates Calendar/Reminders (TCC-gated, needs a real bundle + entitlements to get a
// permission prompt at all — see that app's own top-of-file comment), this app touches nothing
// TCC-gated: MCP network calls need no macOS permission, so a bare `swift run` binary works
// end to end, no packaging/ directory, no code signing, no Info.plist. That's the point of this
// example existing separately rather than as a third tool bolted onto plate-today-tools — it
// shows Core's MCPTool (Path A — see docs/sdk-guide.md ("Two paths to tool-calling")) in its simplest possible setting.
//
// Narrative: ask a free-form question about any public GitHub repository's own documentation,
// answered by Apple's on-device model calling Deepwiki's real hosted MCP server
// (https://mcp.deepwiki.com/mcp, no auth, no API key) — MCPTool built at runtime directly from
// Deepwiki's own JSON Schema, no hand-written Arguments struct for either tool actually offered
// (see the tool-building loop below for why only two of Deepwiki's three tools are offered).
//
//   swift run RepoQA anthropics/claude-code "What is the plugin system?"
//   swift run RepoQA facebook/react                      # defaults to a general "what is this?" question

import Foundation
import FoundationModels
import LocalLMLabSDKCore                                              // ← SDK

// Status/progress goes to stderr; only the model's final answer goes to stdout, so
// `swift run RepoQA … 2>/dev/null` gives you just the answer. (repo-qa-local does the same.)
func note(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }

@available(macOS 26.0, *)
@MainActor
func run() async {
    let arguments = CommandLine.arguments.dropFirst()
    guard let repoName = arguments.first, !repoName.isEmpty else {
        note("""
        usage: swift run RepoQA <owner/repo> [question]
        example: swift run RepoQA anthropics/claude-code "What is the plugin system?"
        """)
        exit(1)
    }
    let question = arguments.dropFirst().joined(separator: " ")
    let effectiveQuestion = question.isEmpty ? "What does this repository do, in a couple sentences?" : question

    let model = SystemLanguageModel.default
    guard case .available = model.availability else {
        note("On-device model unavailable: \(model.availability)")
        return
    }

    // No requestAccess() call anywhere in this file — MCP is the one connector type that was
    // never TCC-gated (see docs/sdk-guide.md's Connectors section vs. its MCP section), so
    // there's no permission step to request before connecting. Contrast with
    // plate-today-tools' requestConnectorAccess(), needed there specifically because Calendar/
    // Reminders are gated and this file's equivalent tools aren't.
    let manager = MCPServerManager()                                  // ← SDK
    note("Connecting to Deepwiki…")
    let connectResult = await manager.addServer(                      // ← SDK
        url: URL(string: "https://mcp.deepwiki.com/mcp")!,
        displayName: "Deepwiki"
    )
    guard case .success(let state) = connectResult else {
        note("Could not connect to Deepwiki: \(connectResult)")
        return
    }

    // Builds a Tool for each of Deepwiki's tools from its own live schema — nothing here knows
    // ask_question's or read_wiki_structure's argument shapes in advance, MCPTool derives both
    // from the server's real JSON Schema at runtime. One deliberate exclusion, not a schema
    // failure: read_wiki_contents dumps a repo's ENTIRE wiki, unscoped, no pagination — confirmed
    // live against anthropics/claude-code at 541,359 characters (~165,000 tokens) for a single
    // call, ~20x this model's whole ~8,000-token context window. The on-device model has no way to
    // know that in advance from the tool's name/description alone, and picked it for a plain
    // "what is the plugin system?" question in real testing, hard-failing the whole session. This
    // is exactly the risk docs/mcp-guide.md ("Connecting to an MCP server") already warns about ("don't naively pass all of
    // them into a LanguageModelSession without picking the ones your prompt actually needs") —
    // MCPTool itself has no way to know a tool's real-world response size from its schema, since
    // JSON Schema describes shape, not payload size; that judgment call is the integrating app's
    // to make, same as everywhere else Core hands you a raw capability and leaves the curation to
    // you. A tool whose schema doesn't build (MCPTool's init throws) is still skipped with a
    // warning rather than aborting the whole run.
    var tools: [any Tool] = []
    for descriptor in state.tools {
        guard descriptor.name != "read_wiki_contents" else {
            note("Skipping \(descriptor.name): excluded by this example — see the comment above.")
            continue
        }
        do {
            tools.append(try MCPTool(descriptor: descriptor, manager: manager))  // ← SDK (Path A)
        } catch {
            note("Skipping \(descriptor.name): \(error)")
        }
    }
    guard !tools.isEmpty else {
        note("Deepwiki didn't offer any usable tools.")
        return
    }
    note("Built \(tools.count) tool(s) from Deepwiki's live schema: \(tools.map(\.name).joined(separator: ", "))")

    let session = LanguageModelSession(tools: tools) {
        "You answer questions about GitHub repositories using the documentation tools available to you. Always ground your answer in what the tools actually return — don't answer from general knowledge if a tool call would give a more specific, current answer."
    }

    let prompt = "Regarding the GitHub repository \"\(repoName)\": \(effectiveQuestion)"
    note("\nAsking: \(prompt)\n")

    do {
        let response = try await session.respond(to: prompt)
        print(response.content)
    } catch {
        note("Error: \(await GenerationErrorDescription.describe(error))")  // ← SDK
    }
}

if #available(macOS 26.0, *) {
    await run()
} else {
    print("Requires macOS 26 or later.")
}
```

**Tally**: of the file's 66 non-comment/non-blank lines, five touch the SDK — this is the entire
surface area needed to go from nothing to "the on-device model calling a real, remote MCP tool
it's never seen before." No `Arguments` struct, no `Tool`-conforming type of this app's own —
`ask_question`'s real schema (including a `repoName: string | string[]` union JSON Schema doesn't
have a single Swift equivalent for) converts automatically, degrading the union to a plain string
leaf per `MCPToolAdapter`'s documented behavior for constructs past the common case. Note the
`read_wiki_contents` exclusion above the tool-building loop: it's app-level curation, not an SDK
behavior — `MCPTool` will happily wrap any tool a server advertises, real-world response size and
all; deciding which of a server's tools are actually safe to hand a small on-device model is
entirely this app's judgment call, the same point docs/mcp-guide.md ("The MCP client API") makes about tool selection
generally.

## `examples/workspace-buddy`

*`Sources/WorkspaceBuddy/WorkspaceBuddyApp.swift` — 173 lines of code (227 with comments) — the plain-SwiftUI UI section is elided below.*

A Mac app that edits a folder of files from a plain-English request ("add a header comment to every file"), with Apple's on-device model reading and changing only the folder you picked. It is the first reference app that writes to disk, and the first sandboxed by default. The model reads, creates and edits the files through `WorkspaceTools` (Path A). The folder-picker/bookmark code (`FolderAccess`) is the documented pattern from
[`sdk-guide.md`'s "Filesystem access" section](sdk-guide.md#filesystem-access-security-scoped-bookmarks-example-not-in-core), extended with one real addition — see the `// ← SDK` markers below and the inline comment
on `withFolderAccessAsync`.

```swift
// Workspace Buddy — the SDK's fourth reference app, and its first that writes to disk. Pick a
// folder, type a request, the on-device model reads/creates/edits files in it via Core's
// WorkspaceTools.swift (Path A). Single-turn per request, same minimal-reference-app shape as
// plate-today/repo-qa — not a full multi-turn chat, deliberately, to keep this focused on the
// filesystem-access story rather than session/history management.
//
// Sandboxed unconditionally (see packaging/WorkspaceBuddy.entitlements) — see this file's
// FolderAccess section for what that actually requires: a security-scoped bookmark, not a plain
// remembered path.

import Foundation
import FoundationModels
import LocalLMLabSDKCore                                              // ← SDK
import SwiftUI

// MARK: - Folder picker + security-scoped bookmark (see docs/sdk-guide.md ("Filesystem access"))

// Verbatim from the guide's "Filesystem access" pattern, with one real addition not covered there: an
// async-aware access wrapper. The guide's own withFolderAccess<T>(_:) brackets a SYNCHRONOUS body —
// fine for a single read, but this app's actual file access happens inside
// LanguageModelSession.respond(to:), which can invoke several tool calls over the course of one
// async call. The security-scoped access window has to stay open for that whole call, not just a
// synchronous setup step — see withFolderAccessAsync(_:) below, which is what this app actually
// uses.
enum FolderAccess {
    private static let bookmarkKey = "workspaceFolderBookmark"

    @MainActor
    static func pickFolder() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Grant Access"
        guard panel.runModal() == .OK, let url = panel.url else { return nil }

        guard let bookmark = try? url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) else { return nil }
        UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
        return url
    }

    static func resolveBookmarkedFolder() -> URL? {
        guard let bookmark = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmark,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else { return nil }

        if isStale {
            if let refreshed = try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) {
                UserDefaults.standard.set(refreshed, forKey: bookmarkKey)
            }
        }
        return url
    }

    // DIFF FROM the guide's synchronous withFolderAccess<T>(_:): this brackets an ASYNC body, so the
    // access window stays open for a whole LanguageModelSession.respond(to:) call — including
    // every WorkspaceTools call the model makes along the way — not just one synchronous read.
    @MainActor
    static func withFolderAccessAsync<T>(_ body: (URL) async throws -> T) async rethrows -> T? {
        guard let url = resolveBookmarkedFolder() else { return nil }
        guard url.startAccessingSecurityScopedResource() else { return nil }
        defer { url.stopAccessingSecurityScopedResource() }
        return try await body(url)
    }
}

// MARK: - View model

@available(macOS 26.0, *)
@MainActor
final class WorkspaceBuddyModel: ObservableObject {
    enum State {
        case idle
        case working
        case ready(String)
        case failed(String)
    }

    @Published private(set) var folderURL: URL?
    @Published private(set) var state: State = .idle

    init() {
        folderURL = FolderAccess.resolveBookmarkedFolder()
    }

    func chooseFolder() {
        guard let url = FolderAccess.pickFolder() else { return }
        folderURL = url
    }

    func submit(_ request: String) {
        let trimmed = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if case .working = state { return }
        state = .working
        Task { await run(trimmed) }
    }

    private func run(_ request: String) async {
        let model = SystemLanguageModel.default
        guard case .available = model.availability else {
            state = .failed("On-device model unavailable: \(model.availability)")
            return
        }

        let result: String? = await FolderAccess.withFolderAccessAsync { root in
            // No DeleteWorkspaceFileTool here — a coding assistant that can delete files
            // unprompted is a meaningfully bigger risk than one that can only read/create/edit;
            // it's still available in Core (see WorkspaceTools.swift) for a host app that
            // explicitly wants it, just not wired in by default here.
            let tools: [any Tool] = [
                ListWorkspaceFilesTool(root: root),                   // ← SDK (Path A)
                ReadWorkspaceFileTool(root: root),                    // ← SDK (Path A)
                WriteWorkspaceFileTool(root: root),                   // ← SDK (Path A)
                EditWorkspaceFileTool(root: root),                    // ← SDK (Path A)
            ]
            let session = LanguageModelSession(tools: tools) {
                """
                You are a coding assistant working in a single project folder. Use \
                listWorkspaceFiles to see what's there and readWorkspaceFile before editing \
                anything — never guess a file's contents. Prefer editWorkspaceFile (a targeted \
                find-and-replace) over writeWorkspaceFile for changes to files that already \
                exist; writeWorkspaceFile fails on an existing file unless you pass overwrite:true, \
                which you should only do to regenerate a file wholesale, never for a partial edit. \
                Explain what you changed and why, briefly.
                """
            }
            do {
                let response = try await session.respond(to: request)
                return response.content
            } catch {
                return "Error: \(await GenerationErrorDescription.describe(error))"  // ← SDK
            }
        }

        guard let result else {
            state = .failed("Could not access the workspace folder — try choosing it again.")
            return
        }
        state = .ready(result)
    }
}

```

**Tally**: of 109 lines of actual code (excluding the UI section, which is plain SwiftUI with no
SDK touchpoints), five lines touch the SDK directly — four Tool instantiations and one error
formatter. The folder-picker/bookmark machinery is entirely `FolderAccess`, the guide's documented
"Filesystem access" pattern rather than Core code — the point being made here isn't "look how much SDK code this
needs," it's the opposite: given a resolved URL, actually reading/writing files safely inside a
sandbox is four one-line Tool instantiations, not a filesystem library to write yourself.

## `examples/components-demo`

*`Sources/ComponentsDemo/ComponentsDemoApp.swift` — 141 lines of code (189 with comments).*

A window for connecting your own MCP servers: add one by address, sign in, browse its tools, resources and prompts, and turn each on or off. It is built on `Components`: the prebuilt server picker, resource/prompt browsing — no hand-written
MCP-management UI at all.

```swift
// Components Demo — the SDK's second reference app. plate-today shows building a real feature on
// Core's API directly; this shows the other half of the pitch: drop in Components' prebuilt
// MCPServerPickerView and get a working "add/manage MCP servers" screen with a few lines of glue
// code, no UI of your own to write.
//
// Packaged as a real signed .app (packaging/build-and-sign.sh) for the same reason plate-today is:
// the OAuth redirect needs a registered URL scheme, which a bare `swift run` binary doesn't have.

import Combine
import LocalLMLabSDKComponents                                        // ← Components
import LocalLMLabSDKCore                                               // ← SDK
import SwiftUI

// MARK: - View model

// Thin glue only — everything interesting (add/reconnect/disconnect/remove, all three auth types,
// the in-flight OAuth overlay) already lives inside MCPServerPickerView itself. This model's only
// job is the one thing that view doesn't do: surface what actually becomes available for a
// FoundationModels tool-calling session once servers are connected, so this app demonstrates the
// whole point of Components (pick servers -> get tools), not just that the picker UI paints.
@available(macOS 26.0, *)
@MainActor
final class ComponentsDemoModel: ObservableObject {
    let manager: MCPServerManagerObservable                           // ← Components (type)
    @Published private(set) var availableTools: [MCPToolDescriptor] = []  // ← SDK (type)
    // What a real host app would do with an attached resource or an expanded prompt is entirely
    // its own business (see MCPResourcesView/MCPPromptsView's doc comment) — this is the simplest
    // possible stand-in for "a text field the model would actually see," just so this app can
    // prove the whole read -> use loop live, the same way the tools panel proves toolsForSession().
    @Published var attachedText = ""
    private var cancellable: AnyCancellable?

    init() {
        let core = MCPServerManager()                                 // ← SDK
        manager = MCPServerManagerObservable(core: core)               // ← Components
        // toolsForSession() itself isn't reactive (it's a plain synchronous query against Core's
        // current state, same shape a real tool-calling call site would use), so re-derive it
        // whenever the picker's own @Published servers dictionary changes, rather than polling.
        // MCPServerState isn't Equatable, so this goes through Combine directly instead of
        // SwiftUI's .onChange (which requires Equatable).
        cancellable = manager.$servers.sink { [weak self] _ in self?.refreshAvailableTools() }  // ← Components ($servers)
    }

    func refreshAvailableTools() {
        availableTools = manager.core.toolsForSession()                // ← SDK
    }

    func attach(_ name: String, _ content: MCPResourceContent) {       // ← SDK (parameter type)
        let text = content.text ?? "(binary content — \(content.mimeType ?? "unknown type"), not shown as text)"
        attachedText += "\n\n[Attached: \(name)]\n\(text)"
    }

    func use(_ prompt: MCPPromptDescriptor, _ messages: [MCPPromptMessage]) {  // ← SDK (parameter types)
        attachedText += "\n\n[Prompt: \(prompt.name)]\n" + messages.map(\.text).joined(separator: "\n\n")
    }
}

// MARK: - UI

@available(macOS 26.0, *)
struct ContentView: View {
    @ObservedObject var model: ComponentsDemoModel
    @State private var showResources = false
    @State private var showPrompts = false

    var body: some View {
        HSplitView {
            MCPServerPickerView(manager: model.manager)                // ← Components
                .frame(minWidth: 480)

            // What a real tool-calling session would actually see right now — makes the
            // add-a-server flow concretely useful to look at, not just a form that saves
            // somewhere invisible.
            VStack(alignment: .leading, spacing: 12) {
                Text("Tools available this session")
                    .font(.headline)
                Text("What LanguageModelSession(tools:) would see right now, from manager.core.toolsForSession() — updates as you add, enable/disable, or remove servers.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Divider()
                if model.availableTools.isEmpty {
                    Text("No tools available yet — add a server and enable some tools.")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(model.availableTools, id: \.name) { tool in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tool.name).font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    Text(tool.description)
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 160)
                }

                Divider()
                HStack {
                    Text("Resources & prompts").font(.headline)
                    Spacer()
                    Button("Resources…") { showResources = true }
                    Button("Prompts…") { showPrompts = true }
                }
                Text("Extracting value beyond tool-calling — read an enabled resource's content, or expand an enabled prompt — via MCPResourcesView/MCPPromptsView. What each does with the result is entirely up to this app (below is just a stand-in for \"a text field the model would see\").")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                ScrollView {
                    Text(model.attachedText.isEmpty ? "Nothing attached yet." : model.attachedText)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(model.attachedText.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }

                Spacer()
            }
            .padding(20)
            .frame(minWidth: 280)
        }
        .frame(minWidth: 800, minHeight: 480)
        .sheet(isPresented: $showResources) {
            VStack(spacing: 0) {
                HStack {
                    Text("Resources").font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Button("Done") { showResources = false }
                }
                .padding(16)
                Divider()
                MCPResourcesView(manager: model.manager, onAttach: { descriptor, content in  // ← Components
                    model.attach(descriptor.name, content)
                })
            }
            .frame(width: 480, height: 480)
        }
        .sheet(isPresented: $showPrompts) {
            VStack(spacing: 0) {
                HStack {
                    Text("Prompts").font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Button("Done") { showPrompts = false }
                }
                .padding(16)
                Divider()
                MCPPromptsView(manager: model.manager, onUse: { prompt, messages in  // ← Components
                    model.use(prompt, messages)
                })
            }
            .frame(width: 480, height: 480)
        }
    }
}

// Handles componentsdemo://oauth/callback directly, the same way plate-today's AppDelegate does
// and for the same reason: WindowGroup treats an open-URL event as a request for a new scene
// instance and would otherwise spin up a second window instead of returning to this one. Distinct
// scheme from both plate-today ("platetoday") and LocalLM Lab itself ("locallmlab") so none
// collide if all three are installed on the same Mac.
@available(macOS 26.0, *)
private final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "componentsdemo" {
            MCPOAuthRedirectListener.shared.handleRedirect(url)        // ← SDK
        }
    }
}

@available(macOS 26.0, *)
@main
struct ComponentsDemoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = ComponentsDemoModel()

    init() {
        MCPOAuthFlow.redirectURI = "componentsdemo://oauth/callback"   // ← SDK
    }

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
        .windowResizability(.contentMinSize)
        .handlesExternalEvents(matching: [])
    }
}
```

**Tally**: of ~150 lines of actual code, three lines build the manager/wrapper and three more drop
in the prebuilt views (`MCPServerPickerView`, `MCPResourcesView`, `MCPPromptsView`) — the rest is
this app's own UI around them (the tools panel, the attached-text display) and the small amount of
glue (`toolsForSession()`, the OAuth scheme/callback wiring) any Core-linked app needs regardless
of whether it uses `Components` or not.

## `examples/code-buddy`

*315 lines of code across the app's two files, `main.swift` + `ProcessTools.swift` (below).*

A command-line coding assistant: point it at a project and give it a task, and a downloaded open-weight model reads and edits the files and runs `git` and the tests until it's done, all on the Mac. It is the fullest **model-layer** example (see also
[`repo-qa-local`](#examplesrepo-qa-local) for the minimal one, and
[`workspace-buddy-local`](#examplesworkspace-buddy-local)
for the sandboxed one, both annotated below), and one of several linking a second binary, `LocalLMLabSDKInference.xcframework`
(the MLX runtime). Lines that touch it are marked `// ← SDK (Inference)`; `// ← SDK` is Core as
elsewhere. With no task it runs a `>>` loop over one persistent session. It downloads an open-weight MLX model on first run (pinned to the exact commit the example was tried against, so a fresh download never silently
picks up whatever `main` has become), then drives Core's Workspace tools + host `Process` tools + (auto) MCP tools through a routed
`LocalLMLabSession`. Ctrl-C cancels the running turn — reaching the `Process` tools so a child
`swift test` is terminated, not orphaned — and quits from an idle prompt. Because a coding agent's
tools change files, and SDK 3.0 denies those when a session has no authorizer, `makeSession` passes
`authorizer: AllowingToolAuthorizer()`: a CLI with nobody at a prompt runs every call unasked (an app
with a UI would pass a `ConfirmingToolAuthorizer`). See
[`sdk-guide.md`, "The model layer"](sdk-guide.md#the-model-layer-models-routing-and-sessions) for the prose.

### `Sources/CodeBuddy/main.swift`

*220 lines of code (295 with comments).*

```swift
import Foundation
import FoundationModels
import LocalLMLabSDKCore                                              // ← SDK
import LocalLMLabSDKInference                                         // ← SDK (Inference)

// code-buddy — a minimal coding agent on the LocalLM SDK.
//              [--test-cmd "<cmd>"] [--no-mcp] [--no-verbose] <workspace-dir> [task...]

// The default models are pinned to the exact commits this example was tried against, so a fresh
// download never silently picks up whatever the repo's `main` has become. A model chosen with
// --heavy / --light isn't listed here; it is pinned to the version you first download instead
// (trust on first use), so re-downloading it later gets the same bytes. To change a default:
// review the new version, then update the repo and its commit together.
let shippedPins: [String: String] = [
    "mlx-community/Qwen3-8B-4bit": "545dc4251c05440727734bcd94334791f6ab0192",
    "mlx-community/Qwen2.5-3B-Instruct-4bit": "4f83f8f146fdf28b512a06562b671d7af4fab457",
]

struct Options {
    var route: RouteName = .heavy                                     // ← SDK
    var heavy = "mlx-community/Qwen3-8B-4bit"
    var light = "mlx-community/Qwen2.5-3B-Instruct-4bit"
    var testCommand = ["swift", "test"]
    var useMCP = true
    var verbose = true
    var workspace = ""
    var task = ""
}

func parseArgs() -> Options {
    var o = Options()
    var rest: [String] = []
    var it = CommandLine.arguments.dropFirst().makeIterator()
    while let a = it.next() {
        switch a {
        case "--route": if let v = it.next() { o.route = RouteName(v) }   // ← SDK
        case "--heavy": if let v = it.next() { o.heavy = v }
        case "--light": if let v = it.next() { o.light = v }
        case "--test-cmd": if let v = it.next() { o.testCommand = v.split(separator: " ").map(String.init) }
        case "--no-mcp": o.useMCP = false
        case "--verbose": o.verbose = true
        case "--no-verbose": o.verbose = false
        default: rest.append(a)
        }
    }
    guard rest.count >= 1 else {
        FileHandle.standardError.write(Data("usage: code-buddy [options] <workspace-dir> [task...]\n".utf8))
        exit(2)
    }
    o.workspace = rest[0]
    o.task = rest.dropFirst().joined(separator: " ")
    return o
}

func note(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }

/// Watch SIGINT on a background dispatch queue so the handler fires even while the main
/// thread is parked in `readLine()`. Built in a *non-isolated* function on purpose: a
/// closure formed in `@MainActor` scope gets inferred as main-actor-isolated, and the
/// Dispatch runtime then asserts it runs on the main queue — it doesn't, so the process
/// traps in `_dispatch_assert_queue_fail`. Keeping this here makes the handler plainly
/// `@Sendable`. It only touches `Interrupt` (Sendable), `note`, and `exit`.
func startSigintWatch(_ interrupt: Interrupt) -> any DispatchSourceSignal {
    signal(SIGINT, SIG_IGN)
    let src = DispatchSource.makeSignalSource(signal: SIGINT, queue: .global())
    src.setEventHandler {
        if interrupt.fire() {
            note("\nquitting…")
            exit(130)  // process is going away; no @MainActor cleanup to do
        }
        note("\n^C  interrupting this turn — Ctrl-C again to quit")
    }
    src.resume()
    return src
}

/// Ctrl-C policy: the first press during a turn cancels *that turn* and drops back to the
/// prompt; a press at an idle prompt — or a second press during a turn — quits.
final class Interrupt: @unchecked Sendable {
    private let lock = NSLock()
    private var turn: Task<Void, Never>?
    private var armed = false  // a turn was already interrupted; next Ctrl-C quits

    func begin(_ t: Task<Void, Never>) { lock.lock(); turn = t; armed = false; lock.unlock() }
    func end() { lock.lock(); turn = nil; armed = false; lock.unlock() }

    /// Handle one Ctrl-C. Returns true if the process should quit now.
    func fire() -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard let turn, !armed else { return true }
        turn.cancel()
        armed = true
        return false
    }
}

@MainActor
func run() async {
    let opts = parseArgs()
    let root = URL(fileURLWithPath: opts.workspace, isDirectory: true)
    guard FileManager.default.fileExists(atPath: root.path) else {
        note("workspace \(root.path) does not exist"); exit(1)
    }

    let mlx = MLXModelProvider(residentModelLimit: 1, pinnedRevisions: shippedPins, pinStore: MLXFilePinStore())   // ← SDK (Inference)
    let lab = LocalLMLab(configuration: .init(providers: [mlx, SystemModelProvider()]))   // ← SDK
    lab.models.route(.heavy, to: ModelID(scheme: "mlx", rest: opts.heavy)!)   // ← SDK
    lab.models.route(.light, to: ModelID(scheme: "mlx", rest: opts.light)!)   // ← SDK

    let modelID = lab.models.modelID(for: opts.route)!               // ← SDK
    note("SDK \(LocalLMLabSDKVersion.current) · route .\(opts.route) → \(modelID)")   // ← SDK

    // Pre-flight + download if needed.
    if case .notDownloaded = lab.models.availability(for: modelID) {  // ← SDK
        let repo = modelID.rest
        let pre = try? await mlx.validate(repo)                       // ← SDK (Inference)
        if let pre, !pre.passed {
            note("pre-flight failed (\(pre.failedStage!.rawValue)): \(pre.detail ?? "")"); exit(1)
        }
        note("downloading \(repo)…")
        do {
            for try await event in mlx.download(repo) {              // ← SDK (Inference)
                if case .progress(_, _, let f) = event {
                    FileHandle.standardError.write(Data("\u{1B}[2K\r  \(Int(f * 100))%".utf8))
                }
            }
            note("\u{1B}[2K\r  done")
        } catch {
            note("download failed: \(error)"); exit(1)
        }
    }
    if let pin = mlx.effectivePin(for: modelID.rest) {               // ← SDK (Inference)
        note("pinned to \(pin.revision.prefix(7)) (\(pin.source == .shipped ? "shipped with this example" : "first download"))")
    }

    // Tools: Core's ready-made Workspace tools (Path A) …
    let tools: [any Tool] = [
        WorkspaceTreeTool(root: root),                               // ← SDK
        SearchWorkspaceTool(root: root),                             // ← SDK
        ReadWorkspaceFileTool(root: root),                           // ← SDK
        ReadFileRangeTool(root: root),                               // ← SDK
        EditWorkspaceFileTool(root: root),                           // ← SDK
        WriteWorkspaceFileTool(root: root),                          // ← SDK
        ListWorkspaceFilesTool(root: root),                          // ← SDK
        GitTool(root: root),
        RunTestsTool(root: root, command: opts.testCommand),
    ]

    // … plus (auto) MCP tools: add a no-auth server and its tools merge into the session.
    if opts.useMCP {
        note("connecting DeepWiki (docs lookup)…")
        let result = await lab.mcp.addServer(url: URL(string: "https://mcp.deepwiki.com/mcp")!, displayName: "DeepWiki")   // ← SDK
        if case .success(let state) = result {
            // read_wiki_contents dumps an entire wiki unscoped — see repo-qa's note.
            for tool in state.tools where tool.name == "read_wiki_contents" {
                lab.mcp.setToolEnabled(false, server: state.id, tool: tool.name)   // ← SDK
            }
            note("  \(lab.mcp.toolsForSession().count) MCP tool(s)")   // ← SDK
        } else {
            note("  MCP unavailable — continuing without it")
        }
    }

    let instructions = """
        You are a coding agent working in the user's repository. Use the tools to explore and \
        change the code — workspaceTree / searchWorkspace / readWorkspaceFile / readFileRange to \
        understand it, editWorkspaceFile for changes, git for read-only history, run_tests to \
        check your work, and the DeepWiki tools … Make the smallest change that solves the task.

        Never describe an edit or a test run instead of doing it … the turn is only done once you \
        have actually called editWorkspaceFile and then run_tests … (full prompt in the source —
        the rules about announcing a plan, indentation, and editWorkspaceFile vs. overwrite exist
        because a small model got each of them wrong in real runs)
        """

    let session: LocalLMLabSession                                   // ← SDK
    do {
        // SDK 3.0: a session with no authorizer is fail-closed (reads run, anything that changes data is denied), and a
        // coding agent's whole job is to edit files and run tests. This is a CLI the developer runs on their own
        // repository with nobody at a prompt, so it says so: every call runs unasked, as it did before 3.0. An app
        // with a UI would pass a ConfirmingToolAuthorizer here instead.
        session = try lab.makeSession(route: opts.route, tools: tools, instructions: instructions,   // ← SDK
                                      authorizer: AllowingToolAuthorizer())   // ← SDK
    } catch {
        note("makeSession failed: \(error)"); exit(1)
    }

    let events = Task { @MainActor in
        for await event in session.events {                          // ← SDK
            switch event {
            case .toolCallStarted(_, let name, _): if opts.verbose { note("  → \(name)") }
            case .toolCallFinished(_, let name, let failed, _): if opts.verbose { note("  \(failed ? "✗" : "✓") \(name)") }
            case .contextCompacted(let n): note("  (compacted \(n) transcript entries)")
            default: break                                           // the other SessionEvent cases (load progress, …)
            }
        }
    }

    // Ctrl-C: first press cancels the running turn, a press at an idle prompt quits.
    let interrupt = Interrupt()
    let sigint = startSigintWatch(interrupt)

    // One turn: stream the model's answer to stdout, through the session's own turn method
    // (not `languageModelSession`, the escape hatch that skips the SDK's turn handling).
    // session.streamResponse yields the reply so far — *usually* append-only — but not across a tool call, and not when a reasoning
    // model drops its <think> block once the answer proper begins. So diff against what we
    // actually printed: extend it when the snapshot grows, and when a snapshot diverges
    // (new segment) print it whole rather than slicing off its head.
    func ask(_ prompt: String) async {
        do {
            var shown = ""
            for try await content in session.streamResponse(to: prompt) {   // ← SDK
                if content.isEmpty || content == shown { continue }
                if content.hasPrefix(shown) {
                    print(content.dropFirst(shown.count), terminator: "")
                } else if shown.hasPrefix(content) {
                    continue  // snapshot shrank but we've already shown it
                } else {
                    print(shown.isEmpty ? content : "\n" + content, terminator: "")
                }
                shown = content
                fflush(stdout)
            }
            print()
        } catch is CancellationError {
            note("\n(interrupted — nothing further will run)")
        } catch {
            if Task.isCancelled {
                note("\n(interrupted — nothing further will run)")
            } else {
                note("\nerror: \(await GenerationErrorDescription.describe(error))")   // ← SDK
            }
        }
    }

    // Run one turn as a cancellable child Task so the Ctrl-C handler can reach it.
    func turn(_ prompt: String) async {
        let t = Task { await ask(prompt) }
        interrupt.begin(t)
        await t.value
        interrupt.end()
    }

    if !opts.task.isEmpty {
        // One-shot: run the task given on the command line and stop.
        note("\n--- task: \(opts.task) ---\n")
        await turn(opts.task)
    } else {
        // Interactive: one persistent session, a >> prompt per turn, until `quit`/Ctrl-D.
        note("\ncode-buddy — interactive. Type a request; `quit`, Ctrl-D, or Ctrl-C at the prompt to exit.\n")
        while true {
            print(">> ", terminator: "")
            fflush(stdout)
            guard let line = readLine() else { note(""); break }     // EOF / Ctrl-D
            let task = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if task.isEmpty { continue }
            if task == "quit" || task == "exit" { break }
            print()
            await turn(task)
            print()
        }
    }

    sigint.cancel()
    session.cancel()                                                 // ← SDK
    await events.value
    note("\ncontext: \(session.contextBudget)")                      // ← SDK
}

await run()
```

**Tally**: of the file's 220 non-comment/non-blank lines, 32 touch the SDK directly (marked
above) — and that 32 is the *entire* model layer: pick providers, name routes, preflight/download,
make a session (with its `AllowingToolAuthorizer`), stream it, watch `.events`, plus the seven ready-made Workspace `Tool`s and the
MCP add-server/tool-disable calls. Everything MLX-specific is a handful of lines (`MLXModelProvider` with its `pinnedRevisions:` /
`pinStore:` pin, `validate`, `download`, `effectivePin(for:)`, and the import); use `ClaudeModelProvider` from `LocalLMLabSDKClaude`
instead (a macOS-27 target — see `sdk-guide.md`, "Targeting macOS 26 and 27") and the rest of the file is unchanged.
`RouteName` is the only new type the caller names by hand. The REPL loop and Ctrl-C handling add
no SDK surface — one persistent `LocalLMLabSession` spans every turn, and `session.cancel()` /
Task cancellation is the whole cancel story.

### `Sources/CodeBuddy/ProcessTools.swift`

*95 lines of code (123 with comments) — host-owned tool code; none of it is SDK API.*

Not SDK code at all — this is the worked example of the **host-owned `Process` tool** pattern:
the SDK has no ready-made git or test tools, so a CLI like this one, distributed outside the Mac App Store,
writes them itself, scoped to the workspace, with its own safety policy. Since 3.0, such an app can also register commands for
the model to run in a sandbox: see [Programs run in a sandbox](sdk-guide.md#what-30-adds-to-tool-safety). Zero `// ← SDK`
marks — it's here to show the boundary, not a touchpoint.

```swift
import Foundation
import FoundationModels

// Host-owned tools built on `Process` — the R15 pattern. The SDK does NOT ship these
// (sandbox + MAS incompatibility); a Developer-ID host implements process execution itself,
// scoped to the workspace, with its own safety policy. This file is that worked example.

/// Runs `exe args` in `cwd`, capturing stdout+stderr, with a timeout and a truncation cap.
///
/// Cancellation-aware: if the calling turn is cancelled (Ctrl-C in the interactive loop),
/// the child gets `SIGTERM` rather than being left to run orphaned.
func runProcess(_ exe: String, _ args: [String], cwd: URL, timeout: TimeInterval = 240) async -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: exe)
    process.arguments = args
    process.currentDirectoryURL = cwd
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe

    do {
        try process.run()
    } catch {
        return "Failed to launch \(exe): \(error.localizedDescription)"
    }

    let deadline = DispatchWorkItem { if process.isRunning { process.terminate() } }
    DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: deadline)

    // Read + wait on a background thread so task cancellation can reach us; on cancel,
    // terminate the child, which closes the pipe and unblocks the read.
    let data: Data = await withTaskCancellationHandler {
        await withCheckedContinuation { (cont: CheckedContinuation<Data, Never>) in
            DispatchQueue.global().async {
                let d = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                cont.resume(returning: d)
            }
        }
    } onCancel: {
        if process.isRunning { process.terminate() }
    }
    deadline.cancel()

    var output = String(decoding: data, as: UTF8.self)
    let cap = 20_000
    if output.count > cap {
        output = String(output.prefix(cap)) + "\n…[truncated, \(output.count) chars total]"
    }
    let status = process.terminationStatus
    return output.isEmpty
        ? "(no output; exit \(status))"
        : "\(output)\n[exit \(status)]"
}

/// Read-only git. Mutating subcommands are refused — the host's policy, not the SDK's.
struct GitTool: Tool {
    let root: URL

    static let readOnlySubcommands: Set<String> = [
        "status", "diff", "log", "show", "branch", "blame", "ls-files", "ls-tree",
        "rev-parse", "describe", "remote", "tag", "shortlog", "grep", "cat-file", "reflog",
    ]

    @Generable struct Arguments {
        @Guide(description: "A read-only git subcommand with its args, e.g. \"status\", \"diff HEAD~1 -- Sources\", \"log --oneline -10\".")
        var command: String
    }

    let name = "git"
    var description: String {
        "Runs a read-only git command in the workspace. Allowed: \(Self.readOnlySubcommands.sorted().joined(separator: ", ")). Mutating commands (commit, push, reset, checkout, clean, rebase) are refused — make edits with editWorkspaceFile instead."
    }

    func call(arguments: Arguments) async throws -> String {
        try Task.checkCancellation()
        let parts = arguments.command
            .split(whereSeparator: { $0 == " " || $0 == "\n" })
            .map(String.init)
        guard let sub = parts.first else { return "No git subcommand given." }
        guard Self.readOnlySubcommands.contains(sub) else {
            return "Refused: '\(sub)' is not an allowed read-only git subcommand."
        }
        return await runProcess("/usr/bin/git", parts, cwd: root)
    }
}

/// Runs the workspace's test command (host-configured — not inferred).
struct RunTestsTool: Tool {
    let root: URL
    /// e.g. `["swift", "test"]` or `["npm", "test", "--silent"]`.
    let command: [String]

    @Generable struct Arguments {
        @Guide(description: "Optional substring to pass to the test runner's filter, to run a subset. Omit to run all tests.")
        var filter: String?
    }

    let name = "run_tests"
    var description: String {
        "Runs the project's test suite (`\(command.joined(separator: " "))`) in the workspace and returns the output. Pass `filter` to run a subset."
    }

    func call(arguments: Arguments) async throws -> String {
        try Task.checkCancellation()
        guard let exe = command.first else { return "No test command configured." }
        var args = Array(command.dropFirst())
        if let filter = arguments.filter, !filter.isEmpty {
            args += ["--filter", filter]  // works for `swift test`; adjust per runner
        }
        let resolved = exe.hasPrefix("/") ? exe : (which(exe) ?? "/usr/bin/env")
        let finalArgs = resolved == "/usr/bin/env" ? [exe] + args : args
        return await runProcess(resolved, finalArgs, cwd: root)
    }

    private func which(_ name: String) -> String? {
        for dir in ["/usr/bin", "/bin", "/usr/local/bin", "/opt/homebrew/bin"] {
            let path = "\(dir)/\(name)"
            if FileManager.default.isExecutableFile(atPath: path) { return path }
        }
        return nil
    }
}
```

**Tally**: zero SDK lines. `GitTool` / `RunTestsTool` conform to FoundationModels' `Tool` exactly
like Core's own tools do, and get merged into the session by the same `makeSession(tools:)` call —
the SDK neither knows nor cares that these ones shell out. The safety policy (read-only git
allow-list, workspace-scoped `cwd`, output cap, timeout) is entirely the host's to write — as is
the cancellation behaviour: `withTaskCancellationHandler` + `Task.checkCancellation()` are what
make Ctrl-C in the REPL terminate a running `swift test` instead of orphaning it.

## `examples/repo-qa-local`

*`Sources/RepoQALocal/main.swift` — 97 lines of code (144 with comments).*

[`repo-qa`](#examplesrepo-qa) above, answering a question from a repository's documentation, with an open-weight MLX model downloaded from Hugging Face and run on the Mac's GPU in place of Apple's on-device one. It is the **minimal** model-layer example, including the **pin**: the default model is tied to the exact Hugging Face commit the example was tried against
(`pinnedRevisions`), and a model you pick with `--model` is pinned on first download
(`MLXFilePinStore`, trust on first use), so a later fresh download never silently fetches whatever
`main` has become. The Deepwiki half is `repo-qa`'s, with one 2.0 difference: the server goes into
**`lab.mcp`** — the lab's one MCP manager — and `makeSession` offers its enabled tools
(`includeMCPTools`), instead of the example building `MCPTool`s itself. A new server's tools start
off, so the example turns on the ones it wants (`MCPTool(descriptor:manager:)` is used only to skip
a tool whose schema doesn't build). Because DeepWiki isn't marked trusted, SDK 3.0 counts its tools
as changes and denies them in a session with no authorizer; this CLI has nobody at a prompt, so
`makeSession` passes `authorizer: AllowingToolAuthorizer()` (an app with a UI would pass a
`ConfirmingToolAuthorizer`). The turn runs on the session's own `respond(to:)`. One of
several examples linking `LocalLMLabSDKInference` (`// ← SDK (Inference)`); `// ← SDK` is Core as
elsewhere.

```swift
// repo-qa-local — repo-qa, but the answer comes from an open-weight model you download and run
// locally (via MLX) instead of Apple's on-device model. The Deepwiki half follows repo-qa's, with
// one change: the MCP server goes into `lab.mcp` (the lab's manager — an app that uses LocalLMLab
// never makes an `MCPServerManager` of its own), and `lab.makeSession(route:)` builds the MCP tools
// from it, instead of repo-qa's own manager + `MCPTool`s + `LanguageModelSession(tools:)`.
//
//   swift run RepoQALocal anthropics/claude-code "What is the plugin system?"
//   swift run RepoQALocal facebook/react                        # default question
//   swift run RepoQALocal --model mlx-community/Qwen2.5-3B-Instruct-4bit apple/swift-nio "..."
//   swift run RepoQALocal --apple anthropics/claude-code "..."  # route to Apple's on-device model instead
//
// First run downloads the model (progress on stderr). Default: mlx-community/Qwen3-8B-4bit —
// see docs/tested-models.md for which open-weight models tool-call reliably.

import Foundation
import FoundationModels
import LocalLMLabSDKCore                                             // ← SDK
import LocalLMLabSDKInference                                        // ← SDK (Inference)

func note(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }

@available(macOS 26.0, *)
@MainActor
func run() async {
    // --- args: [--model <repo>] [--apple] <owner/repo> [question...] ---
    var modelRepo = "mlx-community/Qwen3-8B-4bit"
    var useApple = false
    var rest: [String] = []
    var it = CommandLine.arguments.dropFirst().makeIterator()
    while let a = it.next() {
        switch a {
        case "--model": if let v = it.next() { modelRepo = v }
        case "--apple": useApple = true
        default: rest.append(a)
        }
    }
    guard let repoName = rest.first, !repoName.isEmpty else {
        note("""
        usage: swift run RepoQALocal [--model <hf-repo>] [--apple] <owner/repo> [question]
        example: swift run RepoQALocal anthropics/claude-code "What is the plugin system?"
        """)
        exit(1)
    }
    let question = rest.dropFirst().joined(separator: " ")
    let effectiveQuestion = question.isEmpty ? "What does this repository do, in a couple sentences?" : question

    // --- the model layer: one MLX provider, Apple's on-device model as an alternative, one route ---
    // Pin the default model to the commit this example was tried against, so a fresh download never
    // silently picks up whatever `main` has become. A model chosen with --model is pinned to the
    // version you first download instead (trust on first use). To change the default, review the
    // new version, then update the repo and its commit together.
    let shippedPins = ["mlx-community/Qwen3-8B-4bit": "545dc4251c05440727734bcd94334791f6ab0192"]
    let mlx = MLXModelProvider(residentModelLimit: 1, pinnedRevisions: shippedPins, pinStore: MLXFilePinStore())  // ← SDK (Inference)
    let lab = LocalLMLab(configuration: .init(providers: [mlx, SystemModelProvider()]))  // ← SDK
    let modelID = useApple ? ModelID.system : ModelID(scheme: "mlx", rest: modelRepo)!  // ← SDK
    lab.models.route(.local, to: modelID)                            // ← SDK
    note("model: \(modelID)  ·  SDK \(LocalLMLabSDKVersion.current)")  // ← SDK

    // Preflight + download the MLX weights on first run. (Nothing to download for `--apple`.)
    if !useApple, case .notDownloaded = lab.models.availability(for: modelID) {  // ← SDK
        if let pre = try? await mlx.validate(modelRepo), !pre.passed {  // ← SDK (Inference)
            note("pre-flight failed (\(pre.failedStage?.rawValue ?? "?")): \(pre.detail ?? "")")
            exit(1)
        }
        note("downloading \(modelRepo)…")
        do {
            for try await event in mlx.download(modelRepo) {         // ← SDK (Inference)
                if case .progress(_, _, let f) = event {
                    FileHandle.standardError.write(Data("\u{1B}[2K\r  \(Int(f * 100))%".utf8))
                }
            }
            note("\u{1B}[2K\r  done")
        } catch {
            note("download failed: \(error)"); exit(1)
        }
    }
    if !useApple, let pin = mlx.effectivePin(for: modelRepo) {       // ← SDK (Inference)
        note("pinned to \(pin.revision.prefix(7)) (\(pin.source == .shipped ? "shipped with this example" : "first download"))")
    }

    // --- the Deepwiki half: repo-qa's, with the server in lab.mcp ---

    note("Connecting to Deepwiki…")
    let connectResult = await lab.mcp.addServer(                     // ← SDK
        url: URL(string: "https://mcp.deepwiki.com/mcp")!,
        displayName: "Deepwiki"
    )
    guard case .success(let state) = connectResult else {
        note("Could not connect to Deepwiki: \(connectResult)"); return
    }

    // A new server's tools start disabled (a security default: nothing reaches the model until the
    // host opts in), so enable the ones this example uses. `read_wiki_contents` stays off: it dumps
    // a repo's entire wiki unscoped (~165K tokens for anthropics/claude-code in one call), which
    // `MCPTool` can't know from the schema — that curation is the app's job (see
    // docs/mcp-guide.md ("Connecting to an MCP server")). A tool whose schema doesn't build is skipped, not fatal (makeSession
    // would otherwise fail on it).
    var enabled: [String] = []
    for descriptor in state.tools {
        guard descriptor.name != "read_wiki_contents" else {
            note("Skipping \(descriptor.name): excluded by this example.")
            continue
        }
        do { _ = try MCPTool(descriptor: descriptor, manager: lab.mcp) }  // ← SDK
        catch { note("Skipping \(descriptor.name): \(error)"); continue }
        lab.mcp.setToolEnabled(true, server: state.id, tool: descriptor.name)  // ← SDK
        enabled.append(descriptor.name)
    }
    guard !enabled.isEmpty else { note("Deepwiki didn't offer any usable tools."); return }
    note("Enabled \(enabled.count) tool(s) from Deepwiki's live schema: \(enabled.joined(separator: ", "))")

    // Where repo-qa makes `LanguageModelSession(tools:)`, this calls lab.makeSession(route:) — same
    // FoundationModels session underneath, backed by whichever model the route points at, with
    // lab.mcp's enabled tools included (`includeMCPTools`, on by default).
    let instructions = "You answer questions about GitHub repositories using the documentation tools available to you. Always ground your answer in what the tools actually return — don't answer from general knowledge if a tool call would give a more specific, current answer."
    let session: LocalLMLabSession                                   // ← SDK
    do {
        // SDK 3.0: a session with no authorizer is fail-closed, and DeepWiki isn't marked trusted here, so its tools
        // count as changes and would be denied. This is a CLI asking read-only documentation questions, with nobody at a
        // prompt, so it runs every call unasked, as before 3.0. (An app with a UI passes a ConfirmingToolAuthorizer.)
        session = try lab.makeSession(route: .local, instructions: instructions, includeMCPTools: true,  // ← SDK
                                      authorizer: AllowingToolAuthorizer())  // ← SDK
    } catch {
        note("makeSession failed: \(error)"); exit(1)
    }

    let prompt = "Regarding the GitHub repository \"\(repoName)\": \(effectiveQuestion)"
    note("\nAsking: \(prompt)\n")
    // The session's own turn method (repo-qa calls `session.respond(to:)` on its
    // LanguageModelSession). Not `session.languageModelSession.respond`: that escape hatch skips
    // the context-overflow retry and the per-turn MCP tool refresh.
    do {
        print(try await session.respond(to: prompt))                 // ← SDK
    } catch {
        note("Error: \(await GenerationErrorDescription.describe(error))")  // ← SDK
    }
    session.cancel()                                                 // ← SDK
}

if #available(macOS 26.0, *) {
    await run()
} else {
    print("Requires macOS 26 or later.")
}
```

**Tally**: of the file's 97 non-comment/non-blank lines, 20 touch the SDK directly (marked above).
The model layer is ~8 lines (`MLXModelProvider` / `LocalLMLab` / `ModelID` / `route` /
`availability` / `validate` / `download`, plus the diagnostic `note(...)` line that reads
`LocalLMLabSDKVersion.current`); pinning adds the `shippedPins` dictionary, the `pinStore:` argument
and an `effectivePin(for:)` call that reports which version is in use and where the pin came from
(`.shipped` vs `.captured`). The MCP half is `lab.mcp.addServer`, a `setToolEnabled` per tool, and
`makeSession(includeMCPTools: true, authorizer: AllowingToolAuthorizer())`; `--apple` proves the same route can point at Apple's on-device
model with no other change.

## `examples/workspace-buddy-local`

*`Sources/WorkspaceBuddyLocal/WorkspaceBuddyLocalApp.swift` — 270 lines of code (353 with comments) — the verbatim `FolderAccess` enum and the plain-SwiftUI
UI are elided below.*

[`workspace-buddy`](#examplesworkspace-buddy) above (pick a folder, type a request, and the model edits the files in it) —
same folder-picker, same security-scoped bookmark, same `WorkspaceTools` — but the model is an
open-weight MLX model routed through the model layer. It is the simplest example that runs the
model layer **inside App Sandbox**, so it also needs `com.apple.security.network.client` (to fetch
the weights on first run) on top of `workspace-buddy`'s `files.user-selected.read-write`; the
model downloads into this app's own sandbox container. The model is **pinned** to the exact Hugging Face
commit the app was tried against (`pinnedRevisions:`), so a fresh download always gets those bytes rather
than whatever `main` has become. One of several examples linking
`LocalLMLabSDKInference`. The `FolderAccess` enum is verbatim from `workspace-buddy` and is
elided here — see that section above.

Unlike `workspace-buddy`, which uses Apple's `LanguageModelSession` directly, this app goes through
`makeSession`, and since 3.0 a session with no `authorizer:` refuses writes. So it passes a
`ConfirmingToolAuthorizer` that asks the user, through a small `NSAlert`-based
`AlertConfirmationChannel`, before any write or edit; reads run without asking.

Where `workspace-buddy` awaits `respond(to:)` whole behind a spinner, this one **streams**: an
8B model on the GPU is slow enough that a bare spinner reads as stuck, so the answer renders as
it generates (`streamResponse`) and a `session.events` loop names the tool running during each
pause.

```swift
import Foundation
import FoundationModels
import LocalLMLabSDKCore                                              // ← SDK
import LocalLMLabSDKInference                                         // ← SDK (Inference)
import SwiftUI

// The model this app routes to. Any MLX-format Hugging Face repo — see docs/tested-models.md.
let workspaceModelRepo = "mlx-community/Qwen3-8B-4bit"
// The exact commit of that repo this app was built and tried against. A Hugging Face repo's owner can
// change what `main` points to at any time; pinning means a fresh download (first run, or after the
// user clears the cache) always gets these bytes, never whatever `main` is today. To change the
// model, review the new version, then update both lines.
let workspaceModelRevision = "545dc4251c05440727734bcd94334791f6ab0192"


// MARK: - View model

@available(macOS 26.0, *)
@MainActor
final class WorkspaceBuddyLocalModel: ObservableObject {
    enum State {
        case idle
        case downloadingModel(Double)   // 0…1
        case working(String)            // the model's answer so far — "" until the first token
        case ready(String)
        case failed(String)
    }

    @Published private(set) var folderURL: URL?
    @Published private(set) var state: State = .idle
    // What the model is doing *between* bursts of text — a tool call — so the UI has something to
    // show during the pauses. `nil` = the model is generating (or hasn't started).
    @Published private(set) var activity: String?

    // The model layer: an MLX provider (one model resident at a time), Apple's on-device model
    // kept as a fallback, and one named route pointing at the MLX model.
    private let mlx = MLXModelProvider(                               // ← SDK (Inference)
        residentModelLimit: 1,
        pinnedRevisions: [workspaceModelRepo: workspaceModelRevision])
    private lazy var lab = LocalLMLab(configuration: .init(providers: [mlx, SystemModelProvider()]))   // ← SDK
    private lazy var modelID = ModelID(scheme: "mlx", rest: workspaceModelRepo)!   // ← SDK

    init() {
        folderURL = FolderAccess.resolveBookmarkedFolder()
        lab.models.route(.local, to: modelID)                        // ← SDK
    }

    func chooseFolder() {
        guard let url = FolderAccess.pickFolder() else { return }
        folderURL = url
    }

    func submit(_ request: String) {
        let trimmed = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        switch state {
        case .working, .downloadingModel: return
        default: break
        }
        Task { await run(trimmed) }
    }

    // "Reading a file…" reads better mid-run than the raw tool name "readWorkspaceFile".
    // (`.toolCallStarted` also carries the call's arguments, as a raw string; a label keyed on the
    // tool name is all this line needs.)
    private static func activityLabel(for toolName: String) -> String {
        switch toolName {
        case "listWorkspaceFiles": return "Listing the folder…"
        case "readWorkspaceFile":  return "Reading a file…"
        case "editWorkspaceFile":  return "Editing a file…"
        case "writeWorkspaceFile": return "Writing a new file…"
        default:                   return "Working…"
        }
    }

    private func run(_ request: String) async {
        // 1. Download the model on first use (streams progress into the UI).
        if case .notDownloaded = lab.models.availability(for: modelID) {   // ← SDK
            state = .downloadingModel(0)
            if let pre = try? await mlx.validate(workspaceModelRepo), !pre.passed {   // ← SDK (Inference)
                state = .failed("Model pre-flight failed (\(pre.failedStage?.rawValue ?? "?")): \(pre.detail ?? "")")
                return
            }
            do {
                for try await event in mlx.download(workspaceModelRepo) {   // ← SDK (Inference)
                    if case .progress(_, _, let fraction) = event {
                        state = .downloadingModel(fraction)
                    }
                }
            } catch {
                state = .failed("Model download failed: \(error.localizedDescription)")
                return
            }
        }

        // 2. Run the request. Same as workspace-buddy up to session creation; from there it
        //    streams the answer instead of awaiting `respond(to:)` whole.
        state = .working("")
        activity = nil
        let result: String? = await FolderAccess.withFolderAccessAsync { root in
            let tools: [any Tool] = [
                ListWorkspaceFilesTool(root: root),                  // ← SDK (Path A)
                ReadWorkspaceFileTool(root: root),                   // ← SDK (Path A)
                WriteWorkspaceFileTool(root: root),                  // ← SDK (Path A)
                EditWorkspaceFileTool(root: root),                   // ← SDK (Path A)
            ]
            let instructions = """
                You are a coding assistant working in a single project folder. Use \
                listWorkspaceFiles to see what's there and readWorkspaceFile before editing \
                anything — never guess a file's contents. Prefer editWorkspaceFile (a targeted \
                find-and-replace) over writeWorkspaceFile for changes to files that already \
                exist; writeWorkspaceFile fails on an existing file unless you pass overwrite:true, \
                which you should only do to regenerate a file wholesale, never for a partial edit. \
                Explain what you changed and why, briefly.
                """
            do {
                // The gate: a write or an edit asks the user first (an alert; a real app uses Components'
                // ToolConfirmationPresenter). With no authorizer a session fails closed — reads would run,
                // writes would be denied — so a sample that writes says how writes are decided.
                let session = try self.lab.makeSession(              // ← SDK
                    route: .local, tools: tools, instructions: instructions, includeMCPTools: false,
                    authorizer: ConfirmingToolAuthorizer(channel: AlertConfirmationChannel(),   // ← SDK
                                                         hostTools: .ask(atOrAbove: .mutate, by: .user))   // ← SDK
                )

                // `session.events` is the side-channel around generation — here, which tool the
                // model is running during a pause. Token text stays on `streamResponse` below.
                let events = Task { @MainActor in
                    for await event in session.events {             // ← SDK
                        switch event {
                        case .toolCallStarted(_, let name, _):
                            self.activity = Self.activityLabel(for: name)
                        case .toolCallFinished:
                            self.activity = nil
                        default:
                            break
                        }
                    }
                }
                defer { events.cancel() }

                // session.streamResponse (the session's own turn method) yields the whole answer so far. It's *usually* append-only, but a
                // reasoning model drops its <think> block once the real answer starts, and the
                // snapshot can reset across a tool call — so just show the latest non-empty one
                // rather than diffing. (code-buddy does the careful append-only version, because
                // stdout can't un-print.)
                var text = ""
                for try await latest in session.streamResponse(to: request) {   // ← SDK
                    guard !latest.isEmpty else { continue }
                    text = latest
                    self.activity = nil
                    self.state = .working(text)
                }
                return text
            } catch {
                return "Error: \(await GenerationErrorDescription.describe(error))"   // ← SDK
            }
        }

        activity = nil
        guard let result else {
            state = .failed("Could not access the workspace folder — try choosing it again.")
            return
        }
        state = .ready(result)
    }
}


@available(macOS 26.0, *)
@main
struct WorkspaceBuddyLocalApp: App {
    @StateObject private var model = WorkspaceBuddyLocalModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
        .windowResizability(.contentMinSize)
    }
}

/// Asks the user with an alert before a tool that changes the folder runs. The smallest possible
/// `ToolConfirmationChannel`; Components' `ToolConfirmationPresenter` is the one for a real app.
struct AlertConfirmationChannel: ToolConfirmationChannel {                 // ← SDK
    func requestDecision(for call: PendingToolCall) async -> Bool {        // ← SDK (type)
        await MainActor.run {
            let alert = NSAlert()
            alert.messageText = "Allow \(call.toolName)?"
            alert.informativeText = (call.impactReason.map { $0 + "\n\n" } ?? "") + call.argumentsDescription
            alert.addButton(withTitle: "Allow")
            alert.addButton(withTitle: "Deny")
            return alert.runModal() == .alertFirstButtonReturn
        }
    }
}
```

**Tally**: of 149 lines of actual code (the verbatim `FolderAccess` enum and the plain-SwiftUI
UI section both elided), 21 touch the SDK (marked above). Against `workspace-buddy`'s five (four
Tool instantiations + one error formatter), the delta is the model layer (provider/lab/route setup
and the `pinnedRevisions:` pin, the first-run `availability` check, the `validate` + `download` progress loop), the streaming
turn — `session.events` for the tool-activity line and `streamResponse` instead of `respond` — and
the write gate: the `ConfirmingToolAuthorizer` passed to `makeSession` and the `AlertConfirmationChannel`
it asks through. The four `WorkspaceTools` are identical to `workspace-buddy`'s — the sandbox
changes nothing in the code, only the entitlements.

## `examples/os-matrix`

*`Sources/OSMatrix/main.swift` — 74 lines of code (97 with comments) — the whole file is shown below.*

A command-line tool that lists which model families this Mac can use and runs one turn with two tools. It targets `.macOS("26.0")` and runs unchanged on macOS 26 and macOS 27 — no source `#if`, a single
`#available` block at provider registration. Everything after that block is identical code on both
OSes; the macOS-27-only model families (`PCCModelProvider`, open-weight via `MLXModelProvider`) are
simply absent on 26, and `ModelAvailability.requiresOS` / `lab.models.schemesRequiringNewerOS` are
what a picker reads to show them as disabled rows. See
[`sdk-guide.md`, "Targeting macOS 26 and 27"](sdk-guide.md#targeting-macos-26-and-macos-27-from-one-build). It links
`LocalLMLabSDKInference` for the MLX types but never forces a 27 deployment target — the
`#available` gate is the whole story.

```swift
import Foundation
import FoundationModels
import LocalLMLabSDKCore                                              // ← SDK
import LocalLMLabSDKInference                                         // ← SDK (Inference)

// See Package.swift / README.md for the four scenarios. Run on macOS 26 and macOS 27 — same
// binary, no source `#if`, one `#available` check at provider registration.
//
//   swift run OSMatrix
//   swift run OSMatrix --download mlx-community/Qwen3-4B-4bit   # macOS 27 only; ~2–5 GB

@MainActor
func run() async throws {
    let args = CommandLine.arguments
    let downloadRepo: String? = args.firstIndex(of: "--download").flatMap { i in
        i + 1 < args.count ? args[i + 1] : nil
    }

    // ── Scenario 4: register what the running OS supports ──────────────────────────────────
    // SystemModelProvider works on macOS 26 and 27. The rest need macOS 27, so they go in one
    // #available block. Everything AFTER this line is identical on both OSes.
    var providers: [any ModelProvider] = [SystemModelProvider()]      // ← SDK
    if #available(macOS 27, *) {
        providers.append(PCCModelProvider())                          // ← SDK
        providers.append(MLXModelProvider())                          // ← SDK (Inference)
    }
    let lab = LocalLMLab(configuration: .init(providers: providers))  // ← SDK
    lab.models.route("chat", to: .system)                             // ← SDK

    // ── Model availability table ──────────────────────────────────────────────────────────
    let v = ProcessInfo.processInfo.operatingSystemVersion
    print("Running on macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)\n")
    print("Model families:")
    for id in [ModelID.system, .pcc, ModelID("claude:sonnet5")!,      // ← SDK
               ModelID(scheme: "mlx", rest: "mlx-community/Qwen3-4B-4bit")!] {
        let name = id.rawValue.padding(toLength: 42, withPad: " ", startingAt: 0)
        print("  \(name) \(describe(lab.models.availability(for: id)))")   // ← SDK
    }
    if !lab.models.schemesRequiringNewerOS.isEmpty {                   // ← SDK
        print("\n  (\(lab.models.schemesRequiringNewerOS.joined(separator: ", ")) need macOS 27 — a picker shows these as disabled rows)")
    }

    // ── Scenario 2: `--download` — a feature that only exists on macOS 27 ──────────────────
    if let repo = downloadRepo {
        guard #available(macOS 27, *), !lab.models.downloadableProviders.isEmpty else {   // ← SDK
            print("\n--download needs macOS 27 (open-weight models run via MLX, which is macOS 27+).")
            return
        }
        print("\nDownloading \(repo) from Hugging Face — fetches the weights (typically 2–5 GB)…")
        let installed = try await lab.models.startDownload(repo)   // ← SDK (resolves once the weights are on disk)
        let size = installed.sizeBytes.map { " (\($0 / 1_000_000) MB)" } ?? ""
        print("Done: \(installed.id.rawValue)\(size). It's now .available — route a session to it:")
        print("  lab.models.route(\"chat\", to: ModelID(\"\(installed.id.rawValue)\")!)")
        print("  let session = try lab.makeSession(route: \"chat\")")
        return
    }

    // ── Scenario 3: connector tools that work on both OSes ─────────────────────────────────
    let tools: [any Tool] = [ClockTool(), WeatherTool()]              // ← SDK

    // ── Scenario 1: the same call, identical on 26 and 27 ──────────────────────────────────
    let session = try lab.makeSession(route: "chat", tools: tools,    // ← SDK
        instructions: "You have getCurrentTime and getWeather tools. Use them; be concise.")
    print("\nAsking the on-device model (with tools)…")
    let answer = try await session.respond(to: "What time is it, and what's the weather in Tokyo?")   // ← SDK
    print("→ \(answer)")

    // ── Scenario 2 again: the hint, when --download wasn't passed ──────────────────────────
    if #available(macOS 27, *), !lab.models.downloadableProviders.isEmpty {   // ← SDK
        print("")
        print("Open-weight (MLX) models are available on macOS 27. Download and run one with:")
        print("  swift run OSMatrix --download mlx-community/Qwen3-4B-4bit")
        print("In code that's `try await lab.models.startDownload(\"<hugging-face-repo-id>\")` — an async call your app makes (e.g. from a \"Download\" button). There is no CLI for it in the SDK; `lab.models.downloads` is the observable a picker binds to for a progress bar.")
    } else {
        print("\nOpen-weight (MLX) models need macOS 27 — unavailable here.")
    }
}

func describe(_ a: ModelAvailability) -> String {                     // ← SDK (type)
    switch a {
    case .available: return "available"
    case .notDownloaded: return "not downloaded"
    case .needsCredential: return "needs credential"
    case .unavailable(let kind, let detail):
        if case .requiresOS(let os) = kind { return "requires \(os)" }   // ← SDK (.requiresOS)
        return "unavailable — \(detail)"
    @unknown default:
        return "unknown"
    }
}

do {
    try await run()
} catch {
    FileHandle.standardError.write(Data("error: \(error)\n".utf8))
    exit(1)
}
```

**Tally**: of the file's 74 non-comment/non-blank lines, 18 touch the SDK directly (marked above)
— and every one of the OS-conditional lines is inside the single `if #available(macOS 27, *)`
block at the top (or, for the download flow, a second `#available` check that reads the same
providers). `describe(_:)` is a plain `switch` over `ModelAvailability`; `.requiresOS` is the one
case a 26-aware app has to handle that a 27-only app never sees. No `#if canImport` anywhere —
`LocalLMLabSDKInference` is linked unconditionally and its 27-only providers just aren't appended
on 26. See [`os-matrix`'s README](../examples/os-matrix/#run) for real output from both OSes —
the macOS 27 output there was captured live on this machine; the macOS 26 output wasn't
independently re-verified in this pass.

## `examples/model-switch`

*328 lines of code across the app's four files — `AppModel.swift`, `ProviderGlue.swift`,
`ModelSwitchApp.swift` (all below) and `Keychain.swift` (a 33-line generic-password wrapper, not shown).*

The **online / remote providers** example
([Online providers](remote-providers.md)): a chat
window that talks to Apple's on-device model, PCC, Claude-via-Foundation-Models, and any number of
HTTP providers (GPT, Claude online, OpenRouter, OpenAI-compatible) from one `lab.makeSession`
call, with provider-run web search. It links a **fourth** binary,
`LocalLMLabSDKRemote.xcframework` — lines that touch it are marked `// ← SDK (Remote)`. It also
uses `Components` for the whole settings panel (`// ← Components`); `Components` itself does *not*
link `Remote`, so the two meet through the `RemoteProviderDraft` / `ProviderTestOutcome` data
types and the `onSave` / `onRemove` / `onTest` closures — see `ModelSwitchApp.swift` and
`ProviderGlue.swift` below.

### `Sources/ModelSwitch/AppModel.swift`

*158 lines of code (199 with comments).*

```swift
import Foundation
import Observation
import LocalLMLabSDKCore                                              // ← SDK
import LocalLMLabSDKComponents                                        // ← Components
import LocalLMLabSDKRemote                                            // ← SDK (Remote)

@available(macOS 27, *)
@MainActor
@Observable
final class AppModel {
    let lab: LocalLMLab                                               // ← SDK (type)

    /// Online-provider drafts, persisted by the app: API keys in the Keychain
    /// (`Keychain.swift`), everything else in `UserDefaults` (`persist()`/`restore()`).
    var providers: [RemoteProviderDraft] = [] {                       // ← Components (type)
        didSet { persist() }
    }

    /// The model the next turn will use. Any id from `availableModels`.
    var selectedModel: ModelID = .system                             // ← SDK (type)

    // chat
    var transcript: [ChatLine] = []
    var input: String = ""
    var webSearchThisTurn = false
    var isResponding = false
    var lastError: String?

    struct ChatLine: Identifiable {
        let id = UUID()
        var role: Role
        var text: String
        var searches: [String] = []
        var citations: [Citation] = []                                // ← SDK (type)
        enum Role { case user, assistant }
    }

    init() {
        lab = LocalLMLab(configuration: .init(providers: [SystemModelProvider()]))   // ← SDK
        restore()
    }

    var availableModels: [ModelID] {
        lab.models.knownModels.filter { lab.models.availability(for: $0).isAvailable }   // ← SDK
    }

    // MARK: provider config

    func applyDraft(_ draft: RemoteProviderDraft) {
        guard let idx = providers.firstIndex(where: { $0.scheme == draft.scheme }) else { return }
        var updated = draft
        if let config = draft.makeConfig() {
            // `RemoteModelProvider.init(_:)` always validates — this config's
            // baseURL/apiKey came straight from the settings panel.
            do {
                lab.models.replace(try RemoteModelProvider(config))   // ← SDK (Remote)  — add/replace at runtime
                updated.configured = true
                updated.statusText = "\(config.models.count) model(s) available."
            } catch {
                lab.models.removeProvider(scheme: draft.scheme)       // ← SDK
                updated.configured = false
                updated.statusText = error.localizedDescription
            }
        } else {
            lab.models.removeProvider(scheme: draft.scheme)           // ← SDK
            updated.configured = false
            updated.statusText = "Enter an API key to enable."
        }
        providers[idx] = updated
    }

    func removeDraft(_ draft: RemoteProviderDraft) {
        lab.models.removeProvider(scheme: draft.scheme)               // ← SDK
        if selectedModel.scheme == draft.scheme { selectedModel = .system }
    }

    /// "Test connection" — in-process here since this example links Remote
    /// directly. A host split across two binaries (a macOS 26 app plus a macOS 27 helper)
    /// would round-trip this call through the helper instead.
    ///
    /// Every configured model, not just the first — a valid key doesn't mean a second or
    /// third model id the user just typed in is real.
    func testDraft(_ draft: RemoteProviderDraft) async -> ProviderTestOutcome {   // ← Components (type)
        guard let config = draft.makeConfig(), !config.models.isEmpty else {
            return .unableToRun("Add a model id and an API key first.")
        }
        let provider: RemoteModelProvider                             // ← SDK (Remote)
        do {
            provider = try RemoteModelProvider(config)                // ← SDK (Remote)
        } catch {
            return .unableToRun(error.localizedDescription)
        }
        var results: [ProviderTestOutcome.ModelResult] = []
        for model in config.models {
            guard let modelID = ModelID(scheme: config.scheme, rest: model.id) else {   // ← SDK
                results.append(.init(modelId: model.id, ok: false, detail: "isn't a valid model id."))
                continue
            }
            let availability = await provider.probe(for: modelID)     // ← SDK (Remote)  — zero-token key/model/reachability check
            let detail: String
            switch availability {
            case .available: detail = "Available."
            case .needsCredential: detail = "The API key was rejected."
            case .unavailable(_, let d): detail = d
            default: detail = "Unknown status."
            }
            results.append(.init(modelId: model.id, ok: availability.isAvailable, detail: detail))
        }
        return ProviderTestOutcome(results: results)
    }

    // MARK: chat

    func send() async {
        let prompt = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !isResponding else { return }
        input = ""
        lastError = nil
        transcript.append(.init(role: .user, text: prompt))
        var line = ChatLine(role: .assistant, text: "")
        transcript.append(line)
        let lineID = line.id
        isResponding = true
        defer { isResponding = false }

        do {
            lab.models.route("chat", to: selectedModel)               // ← SDK  — one route, repointed per turn
            let session = try lab.makeSession(                        // ← SDK
                route: "chat",
                instructions: "You are a helpful assistant. Be concise.",
                options: .init(webSearch: webSearchThisTurn))         // ← SDK (SessionOptions) — provider runs the search

            let events = Task { [weak self] in
                for await event in session.events {                   // ← SDK
                    guard let self else { return }
                    if case .serverToolCall(let a) = event, case .webSearch(let q, _) = a.kind {   // ← SDK
                        self.update(lineID) { $0.searches.append(contentsOf: q) }
                    }
                }
            }

            let answer = try await session.respond(to: prompt)       // ← SDK
            events.cancel()
            line.text = answer
            update(lineID) { $0.text = answer; $0.citations = session.citations }   // ← SDK  — web-search sources
        } catch {
            let message = (error as? LocalLMLabError)?.errorDescription ?? "\(error)"   // ← SDK
            lastError = message
            update(lineID) { $0.text = "⚠️ \(message)" }
        }
    }

    private func update(_ id: UUID, _ mutate: (inout ChatLine) -> Void) {
        guard let idx = transcript.firstIndex(where: { $0.id == id }) else { return }
        mutate(&transcript[idx])
    }

    // MARK: persistence
    //
    // API keys go in the Keychain (`Keychain.swift`), keyed by the
    // provider's `scheme` — never in `UserDefaults`, which is a plaintext plist. Everything
    // else about a provider draft (base URL, model list, web-search settings) isn't a secret
    // and stays in `UserDefaults` as before.

    private static let key = "modelswitch.providers.v1"

    private func persist() {
        let plain = providers.map { d -> [String: String] in
            Keychain.set(d.apiKey.isEmpty ? nil : d.apiKey, for: d.scheme)
            return ["scheme": d.scheme, "displayName": d.displayName, "kind": d.kind.rawValue,
                    "baseURL": d.baseURL,
                    "models": d.models.joined(separator: "\n"),
                    "webSearchSupported": String(d.webSearchSupported),
                    "webSearchEnabled": String(d.webSearchEnabled),
                    "maxSearches": String(d.maxSearches)]
        }
        UserDefaults.standard.set(plain, forKey: Self.key)
    }

    private func restore() {
        let rows = UserDefaults.standard.array(forKey: Self.key) as? [[String: String]] ?? []
        providers = rows.compactMap { r in
            guard let scheme = r["scheme"], let kindRaw = r["kind"],
                  let kind = RemoteProviderKind(rawValue: kindRaw) else { return nil }   // ← Components (type)
            var d = RemoteProviderDraft(
                scheme: scheme, displayName: r["displayName"] ?? scheme, kind: kind,
                baseURL: r["baseURL"] ?? "", apiKey: Keychain.string(for: scheme) ?? "",
                models: (r["models"] ?? "").split(whereSeparator: \.isNewline).map(String.init),
                webSearchSupported: r["webSearchSupported"] == "true",
                webSearchEnabled: r["webSearchEnabled"] == "true",
                maxSearches: Int(r["maxSearches"] ?? "5") ?? 5)
            if let config = d.makeConfig(), let provider = try? RemoteModelProvider(config) {   // ← SDK (Remote)
                lab.models.replace(provider)                          // ← SDK (Remote)
                d.configured = true
            }
            return d
        }
    }
}
```

### `Sources/ModelSwitch/ProviderGlue.swift`

*35 lines of code — the small provider-config glue `AppModel.swift` and `ModelSwitchApp.swift`
both call into.*

```swift
import Foundation
import LocalLMLabSDKCore                                              // ← SDK
import LocalLMLabSDKComponents                                        // ← Components
import LocalLMLabSDKRemote                                            // ← SDK (Remote)

extension RemoteProviderDraft {
    /// Build the model-layer config this draft describes. `nil` if it can't be used yet
    /// (no key / no base URL).
    func makeConfig() -> RemoteProviderConfig? {                      // ← SDK (Remote) (type)
        let models = self.models.map { RemoteModel(id: $0) }          // ← SDK (Remote)
        var config: RemoteProviderConfig

        switch kind {
        case .openAIChat:
            guard !apiKey.isEmpty else { return nil }
            config = .openAI(apiKey: apiKey, models: models)          // ← SDK (Remote) (preset)
        case .openAIResponses:
            guard !apiKey.isEmpty else { return nil }
            config = .openAIResponses(apiKey: apiKey, models: models) // ← SDK (Remote) (preset)
        case .anthropic:
            guard !apiKey.isEmpty else { return nil }
            config = .anthropic(apiKey: apiKey, models: models)       // ← SDK (Remote) (preset)
        case .openRouter:
            guard !apiKey.isEmpty else { return nil }
            config = .openRouter(apiKey: apiKey, models: models)      // ← SDK (Remote) (preset)
        case .openAICompatible:
            guard let url = URL(string: baseURL), !baseURL.isEmpty else { return nil }
            config = .openAICompatible(                               // ← SDK (Remote) (escape hatch)
                scheme: scheme, displayName: displayName, baseURL: url,
                apiKey: apiKey.isEmpty ? nil : apiKey, models: models)
        }

        // Carry the panel's web-search checkbox into the provider defaults.
        if webSearchSupported {
            config.capabilities.insert(.webSearch)                    // ← SDK (Remote)
            config.defaultOptions.webSearch = webSearchEnabled        // ← SDK (Remote)
            config.defaultOptions.webSearchMaxUses = maxSearches      // ← SDK (Remote)
        }
        return config
    }
}
```

**Tally**: the whole model layer here is `lab.models.replace(_:)` / `.removeProvider(scheme:)` to
reconfigure at runtime, `.route` + `makeSession(options:)` per turn, and `session.events` /
`session.citations` for the web-search side-channel. Everything provider-specific — dialects,
base URLs, auth, presets — is data inside `RemoteProviderConfig`, built once in the 35-line
`ProviderGlue.swift`. `probe(for:)` is the one call that hits the network without spending a
token, and it's what the settings panel's **Test connection** button runs.

### `Sources/ModelSwitch/ModelSwitchApp.swift`

*102 lines of code (112 with comments) — the `ChatView` UI is elided below.*

The `Components` half: `AIModelsSettingsView` is the entire "AI Models" settings panel — add a
provider, key field, per-model rows, a web-search toggle + max-searches stepper, and a **Test
connection** button. The host supplies four things and writes no settings UI of its own.

```swift
import SwiftUI
import LocalLMLabSDKCore                                              // ← SDK
import LocalLMLabSDKComponents                                        // ← Components

@main
@available(macOS 27, *)
struct ModelSwitchApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup("Model Switch") {
            ChatView(model: model)
                .frame(minWidth: 520, minHeight: 460)
        }
        Settings {
            SettingsScreen(model: model)
                .frame(width: 560, height: 620)
        }
    }
}

@available(macOS 27, *)
private struct SettingsScreen: View {
    @Bindable var model: AppModel
    var body: some View {
        AIModelsSettingsView(                                         // ← Components  — the whole panel
            registry: model.lab.models,                               // ← SDK  — built-in models come from here
            providers: $model.providers,
            onSave: { model.applyDraft($0) },
            onRemove: { model.removeDraft($0) },
            onTest: { await model.testDraft($0) })
    }
}
```

**Tally**: three lines. `AIModelsSettingsView(registry:providers:onSave:onRemove:onTest:)` is the
whole settings surface; the `ChatView` (model `Picker` bound to `model.availableModels`, a
web-search `Toggle`, the transcript) is ordinary SwiftUI and is elided here. The closures are the
seam that keeps `Components` free of any dependency on `Remote`.

## `examples/security-demo`

*432 lines of code across 7 files (588 with comments); the SDK surface is two of them — `DemoSecurity.swift` and `AppModel.swift` (both below). The three view files (`SecurityPane`, `RunPane`, `ContentView`) and `SecurityDemoApp` are ordinary SwiftUI, elided — except `ContentView`'s one `.toolConfirmationSheet(model.presenter)` line, which is the whole confirmation UI; `Keychain.swift` is 33 lines of `SecItem*` with no SDK in it (a credential belongs in the Keychain, not `UserDefaults` — that's the only reason it exists).*

A hosted model that can edit your Calendar and call Todoist, and a Security panel that decides which of its tools it gets and which calls ask you first.

### `Sources/SecurityDemo/DemoSecurity.swift`

This file is the whole idea: a "Security panel" is **two SDK levers**, and nothing else. In 2.0
the second lever is stated **where the tools come from** — the app's own tools on the
authorizer, an MCP server's on `lab.mcp` ([sdk-guide.md ("Tool authorization")](sdk-guide.md#tool-authorization-two-levers--which-tools-and-whether-they-ask-first)). `DemoSecurity` is the observable UI state; `DemoPolicy` is the immutable snapshot a run takes so editing the panel mid-turn can't change a session already built (the same split `SecurityPolicy` uses in LocalLM Lab).

```swift
import FoundationModels
import LocalLMLabSDKCore                                              // ← SDK
import Observation

enum ConnectorLevel: String, CaseIterable, Identifiable, Sendable {
    case readOnly = "Read-only"
    case changes  = "Changes"
    case full     = "Full"

    var id: String { rawValue }

    /// The selection ceiling this level implies. `Sequence.limited(toMaxImpact:)` keeps a tool
    /// only if its `ImpactRatedTool.impact` is at or below this.
    var maxImpact: ToolImpact {                                       // ← SDK  — .read < .mutate < .destructive
        switch self {
        case .readOnly: return .read
        case .changes:  return .mutate
        case .full:     return .destructive
        }
    }
}

@MainActor
@Observable
final class DemoSecurity {
    /// Applies to the Calendar connector's tools. Todoist tools are opaque (all `.mutate`), so
    /// there's no useful level split for them — only the confirm toggle.
    var calendarLevel: ConnectorLevel = .changes

    /// Ask before each Calendar change the model attempts.
    var calendarConfirm = true

    /// Ask before each Todoist (MCP) tool call.
    var todoistConfirm = true

    func snapshot() -> DemoPolicy {
        DemoPolicy(calendarLevel: calendarLevel,
                   calendarConfirm: calendarConfirm,
                   todoistConfirm: todoistConfirm)
    }
}

struct DemoPolicy: Sendable {
    var calendarLevel: ConnectorLevel
    var calendarConfirm: Bool
    var todoistConfirm: Bool

    /// Lever 1 — selection: filter the Calendar tool list down to `calendarLevel`.
    func limitedCalendarTools(_ tools: [any Tool]) -> [any Tool] {
        tools.limited(toMaxImpact: calendarLevel.maxImpact)           // ← SDK  — Sequence<any Tool> extension
    }

    /// Lever 2 — invocation. The app's own tools (here only Calendar's): ask before a change when
    /// the toggle is on. Reads always run.
    var calendarApproval: ToolApproval {                              // ← SDK  — .allow | .ask(atOrAbove:by:)
        calendarConfirm ? .ask(atOrAbove: .mutate, by: .user) : .allow   // ← SDK
    }

    /// Lever 2 — invocation, per MCP server (`lab.mcp.setToolApproval`). Todoist stays untrusted, so
    /// its tools all count as changes: `nil` (the untrusted default) asks before each call.
    var todoistApproval: ToolApproval? {                              // ← SDK
        todoistConfirm ? nil : .allow
    }
}
```

### `Sources/SecurityDemo/AppModel.swift`

*159 lines of code (230 with comments); excerpted below.* `bootstrap()` is the host-app setup a real app would give proper UI (register providers, grant Calendar, connect Todoist MCP). `run()` is the payoff — `DemoPolicy` → a tool list + an authorizer → `lab.makeSession`. The run **always** passes a `ConfirmingToolAuthorizer`: since SDK 3.0 a session with no authorizer fails closed (reads run, every change and every untrusted MCP call is denied). With both confirm toggles off, both approvals are `.allow`, so every call runs unasked.

```swift
import Foundation
import FoundationModels
import LocalLMLabSDKComponents                                        // ← Components
import LocalLMLabSDKCore                                              // ← SDK
import LocalLMLabSDKRemote                                            // ← SDK (Remote)

@MainActor
@Observable
final class AppModel {
    let security = DemoSecurity()

    /// The SwiftUI-facing confirmation channel. `ConfirmingToolAuthorizer` calls into this; the
    /// view renders its queue via `.toolConfirmationSheet(presenter)`.
    @ObservationIgnored let presenter = ToolConfirmationPresenter()    // ← Components  — the ToolConfirmationChannel

    private(set) var lab: LocalLMLab!                                  // ← SDK
    private(set) var availableProviders: [FrontierProvider] = []
    var provider: FrontierProvider = .anthropic

    // run state
    var prompt = "Add a 'Dentist' event tomorrow at 3pm, and add a 'Buy milk' task to Todoist."
    var output = ""
    var toolLog: [String] = []
    var isRunning = false
    var elapsed: TimeInterval = 0

    private func registerProvider(_ p: FrontierProvider, key: String) {
        var cfg = p == .anthropic
            ? RemoteProviderConfig.anthropic(apiKey: key)             // ← SDK (Remote) (preset)
            : RemoteProviderConfig.openAIResponses(apiKey: key)       // ← SDK (Remote) (preset); gpt-6-luna takes tools here, not on Chat Completions
        cfg.allowArbitraryModelIDs = true                            // ← SDK (Remote)
        do {
            lab.models.replace(try RemoteModelProvider(cfg))   // ← SDK  — register-or-swap by scheme
        } catch {
            providerNote = "Couldn't use that key: \(error.localizedDescription)"
        }
    }

    private func bootstrap() async {
        // `lab` exists from the start (possibly with no providers) so a key pasted into the UI
        // can be registered live.
        lab = LocalLMLab()                                            // ← SDK  — empty; a pasted key is registered live
        for p in FrontierProvider.allCases where hasKey(for: p) {
            registerProvider(p, key: storedKey(for: p))               // ← SDK (Remote)  — see above
            availableProviders.append(p)
        }
        if let first = availableProviders.first { provider = first }
        if availableProviders.isEmpty {
            providerNote = "Paste an Anthropic or OpenAI API key below to run."
        }

        // Calendar — a real app has its own permission screen; here we just ask on launch.
        let access = await CalendarAccess.requestAccess()             // ← SDK  — EventKit + the Info.plist-key check
        if !access.granted { appendSetup(access.error ?? "…") }

        // Todoist MCP — connect in-process and enable the two tools the demo drives.
        let auth: (type: MCPAuthType, token: String?) = {   // ← SDK (type)
            if let t = ProcessInfo.processInfo.environment["TODOIST_MCP_TOKEN"], !t.isEmpty { return (.pat, t) }
            return (.none, nil)
        }()
        switch await lab.mcp.addServer(url: todoistURL, displayName: "todoist",   // ← SDK
                                       authType: auth.type, patToken: auth.token) {
        case .success(let state):
            for tool in todoistTools where state.tools.contains(where: { $0.name == tool }) {
                lab.mcp.setToolEnabled(true, server: state.id, tool: tool)   // ← SDK
            }
        case .failure(let error): appendSetup("Couldn't connect Todoist MCP: \(error)…")
        }
    }

    private func appendSetup(_ line: String) { connectorNotes.append(line) }

    // MARK: run — DemoSecurity → SDK

    func run() async {
        // …ticker Task for the elapsed timer, elided…
        do {
            guard let modelID = ModelID(scheme: provider.scheme, rest: modelName) else { … }   // ← SDK
            lab.models.route("frontier", to: modelID)                 // ← SDK

            // Snapshot the panel now — the rest of this run uses a fixed policy.
            let policy = security.snapshot()

            // Lever 1 — selection. Build the full Calendar tool set, then filter to the level.
            // ClockTool is always on — the model needs "today" to reason about "tomorrow", and
            // it's `.read`, so it survives every level.
            let hostTools: [any Tool] = [ClockTool()] + policy.limitedCalendarTools([   // ← SDK  — Core's EventKit tools
                GetUpcomingEventsTool(),
                AddCalendarEventTool(),
                UpdateCalendarEventTool(),
                DeleteCalendarEventTool(),
            ])

            // Lever 2 — invocation. Todoist's approval lives on its server in `lab.mcp`; the
            // Calendar tools' on the authorizer. Always pass one: with no authorizer, the SDK fails
            // closed (reads run, every change and every untrusted MCP call is denied). With both
            // toggles off, both approvals are `.allow`, so every call runs unasked.
            lab.mcp.setToolApproval(policy.todoistApproval, server: MCPServerID(rawValue: todoistURL.absoluteString))   // ← SDK  — per-server approval
            let authorizer = ConfirmingToolAuthorizer(channel: presenter, hostTools: policy.calendarApproval)   // ← SDK

            let session = try lab.makeSession(                        // ← SDK
                route: "frontier",
                tools: hostTools,
                instructions: "…",
                includeMCPTools: true,          // pulls the enabled Todoist tools, tagged .mcp
                authorizer: authorizer)

            let events = Task { [weak self] in
                for await ev in session.events {                      // ← SDK  — toolCallStarted / toolCallFinished → the "Tool calls" list
                    // …append to toolLog…
                }
            }
            defer { events.cancel() }

            output = try await session.respond(to: prompt)           // ← SDK
        } catch {
            output = "Error: " + ((error as? LocalLMLabError)?.errorDescription ?? "\(error)")   // ← SDK
        }
    }
}
```

**Tally**: of the file's 159 non-comment/non-blank lines, 21 touch the SDK directly (marked
above, plus 2 more marked `← Components`) — and every SDK one is either setup (`LocalLMLab()`,
`registerProvider`, `addServer` + `setToolEnabled`,
`CalendarAccess.requestAccess`) or the one `run()` call site: `route` → build `hostTools` with
`limited(toMaxImpact:)` → set Todoist's approval with `setToolApproval` → a
`ConfirmingToolAuthorizer` carrying Calendar's approval → `makeSession(authorizer:)` →
`respond`. `DemoSecurity.swift` adds 6 more: the import, `maxImpact`'s `ToolImpact`, and 4 in `DemoPolicy` — the two levers themselves.
The `ToolConfirmationPresenter` + `.toolConfirmationSheet(_:)` (in `ContentView`, one line) is
the entire confirmation UI. Nothing in the three panel views touches the SDK — they bind to
`DemoSecurity`, and the snapshot does the rest.

## `examples/aiql`

*`Sources/AIQL/AIQLApp.swift` — 403 lines of code (515 with comments) — one file: view model +
pipeline + SwiftUI UI. The `FolderAccess` enum and the `ContentView` UI are elided below.*

A Mac app that turns a plain-English request about a dataset from an MCP data source into a `.csv` file: a local model writes one SQL query, and the app runs it and saves the rows. The **file-backed MCP tools + `loadTable` + `sqlQuery`** showcase
([`sdk-guide.md`, "`FileBackedTool` + the AIQL data verbs"](sdk-guide.md#filebackedtool--the-aiql-data-verbs-a-mechanical-mcp-dataset--csv-pipeline)):
type a local model, an MCP data source, and a plain-English request; the app pulls the dataset
into a file (so the raw payload never enters the model's context), `loadTable`s it into an
ephemeral SQLite table, and has the model write **one read-only `SELECT`** to a CSV. The model
names a table and describes one query — it never handles a row, and can't drop a step, because
there's only ever one query call. `WHERE` / `BETWEEN` / `ORDER BY … LIMIT` / `JOIN` run inside
SQLite. In 2.0 the data tools come from **`lab.mcp`**: the app adds the server there, turns on its
four most data-like tools, and sets `lab.mcp.setFileBackedOutput(MCPFileBackedOutput(root:…), server:)`
for the run's folder, so `makeSession(includeMCPTools: true)` offers each with a `saveAs` argument
that writes its result to a file — under `raw/`, data-file types only (the default `SaveAsPolicy`).
The server you add isn't marked trusted, so SDK 3.0 counts its tools as changes and denies them in a
session with no authorizer; AIQL only reads (one `SELECT` per question) from a server the user added,
so `makeSession` passes `authorizer: AllowingToolAuthorizer()` (an app that wants a prompt would pass
a `ConfirmingToolAuthorizer`). Links `LocalLMLabSDKInference` for the MLX model. Because the model
field is free text, the app can't pin everything ahead of time, so it layers three supply-chain
controls: the default model is **pinned** to a reviewed commit (`pinnedRevisions:`), any other model
is pinned on first download (`MLXFilePinStore`), and a **trust policy** (`MlxCommunityOnly`) limits
which repos can be fetched at all; downloads are hash-verified by default. `FolderAccess` is
verbatim from `workspace-buddy-local` (`sdk-guide.md`, "Filesystem access") and elided.

```swift
// AIQL — "ask your data". A SwiftUI app aimed at someone who lives in a marketing tool, not a
// terminal: type a local model, an MCP data source, and a plain-English request; press Go.
//
//   Go  →  (1) connect to the MCP server (public, or an OAuth sign-in in the browser)
//          (2) download the local model if it isn't cached yet
//          (3) run the pipeline: pull the dataset into a file (FileBackedTool — the raw payload
//              never enters the model's context), loadTable it into an ephemeral SQLite table,
//              then one read-only sqlQuery (SELECT) → a CSV in the folder you chose.
//
// The model only writes the SQL — the host runs it read-only and the rows never enter the
// model's context, so there is nothing to fabricate. loadTable + sqlQuery are Core tools; see
// docs/sdk-guide.md ("`FileBackedTool` + the AIQL data verbs").
//
// Structure borrowed from: workspace-buddy-local (SwiftUI + App Sandbox + MLX model + folder
// picker + security-scoped bookmark), plate-today (MCP client + OAuth redirect via AppDelegate),
// repo-qa (tools from a live MCP schema — here built by makeSession from lab.mcp, file-backed).

import AppKit
import Foundation
import FoundationModels
import LocalLMLabSDKCore                                             // ← SDK
import LocalLMLabSDKInference                                        // ← SDK (Inference)
import SwiftUI

// MARK: - Folder picker + security-scoped bookmark (docs/sdk-guide.md ("Filesystem access")) — verbatim from workspace-buddy-local

// … FolderAccess — elided (see the section intro)

// MARK: - Trust policy

/// Which repos this app will fetch. The SDK ships no allow-list (that's the host's call); this app
/// allows one namespace. Widen it here if you want other publishers — each one is a party whose
/// uploads your users will run.
struct MlxCommunityOnly: MLXModelTrustPolicy {                       // ← SDK (Inference)
    func evaluate(repoID: String) async -> MLXModelTrustDecision {   // ← SDK (Inference)
        repoID.hasPrefix("mlx-community/") ? .allow : .deny(reason: "only mlx-community models are allowed in this app")  // ← SDK (Inference)
    }
}

// MARK: - View model

@available(macOS 27.0, *)
@MainActor
final class AIQLModel: ObservableObject {
    enum Stage: Equatable {
        case idle
        case connecting
        case downloadingModel(Double)      // 0…1
        case running
        case done(fileName: String, csv: String, folder: URL)
        case failed(String)
    }

    static let defaultModelRepo = "mlx-community/Qwen3-14B-4bit"
    // Commit of the default model this app was tried against. Update after reviewing a new version.
    static let defaultModelRevision = "a4d9b2df59d2c150bef02fcbe0d91046b7ca33a4"
    @Published var modelRepo = AIQLModel.defaultModelRepo
    @Published var serverURLString = "https://econ-index.mcp.claude.com/mcp"
    @Published var request = ""
    @Published private(set) var folderURL: URL?
    @Published private(set) var stage: Stage = .idle
    @Published private(set) var steps: [String] = []   // friendly progress lines

    // The field is free text, so this app can't pin everything ahead of time. Two layers instead:
    //  - the default model is pinned to a commit this app shipped with (developer-vouched);
    //  - any other model is pinned on first download (`MLXFilePinStore`, kept outside the model
    //    cache), so re-downloading later fetches the same version the user first got.
    // A trust policy limits which repos can be fetched at all; downloads are hash-verified by default.
    private let mlx = MLXModelProvider(                              // ← SDK (Inference)
        residentModelLimit: 1,
        pinnedRevisions: [AIQLModel.defaultModelRepo: AIQLModel.defaultModelRevision],
        supplyChainPolicy: MLXSupplyChainPolicy(trustPolicy: MlxCommunityOnly()),  // ← SDK (Inference)
        pinStore: MLXFilePinStore())                                 // ← SDK (Inference)
    // The MCP server goes into `lab.mcp`, the lab's manager — an app that uses LocalLMLab never
    // makes an `MCPServerManager` of its own.
    private lazy var lab = LocalLMLab(configuration: .init(providers: [mlx, SystemModelProvider()]))  // ← SDK

    init() {
        folderURL = FolderAccess.resolveBookmarkedFolder()
    }

    var isBusy: Bool {
        switch stage {
        case .connecting, .downloadingModel, .running: return true
        default: return false
        }
    }

    var canGo: Bool {
        folderURL != nil
            && !modelRepo.trimmingCharacters(in: .whitespaces).isEmpty
            && URL(string: serverURLString.trimmingCharacters(in: .whitespaces))?.scheme != nil
            && !request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !isBusy
    }

    func chooseFolder() {
        if let url = FolderAccess.pickFolder() { folderURL = url }
    }

    func go() {
        guard canGo else { return }
        Task { await run() }
    }

    private func step(_ line: String) { steps.append(line) }

    private func run() async {
        steps = []
        let prompt = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let serverURL = URL(string: serverURLString.trimmingCharacters(in: .whitespaces)), serverURL.scheme != nil else {
            stage = .failed("That MCP server address doesn't look like a web link."); return
        }
        guard let modelID = ModelID(scheme: "mlx", rest: modelRepo.trimmingCharacters(in: .whitespaces)) else {  // ← SDK
            stage = .failed("The model name should look like mlx-community/Qwen3-8B-4bit."); return
        }
        lab.models.route(.local, to: modelID)                        // ← SDK

        // 1 — connect (triggers an OAuth browser sign-in automatically if the server needs one)
        stage = .connecting
        step("Connecting to \(serverURL.host ?? serverURL.absoluteString)…")
        let connection = await lab.mcp.addServer(url: serverURL, displayName: serverURL.host ?? "MCP server")  // ← SDK
        guard case .success(let server) = connection else {
            if case .failure(let error) = connection {
                stage = .failed("Couldn't connect to that MCP server — \(Self.describe(error))")
            } else {
                stage = .failed("Couldn't connect to that MCP server.")
            }
            return
        }
        guard !server.tools.isEmpty else {
            stage = .failed("Connected, but that server didn't offer any tools to get data from."); return
        }
        step("Connected — \(server.tools.count) data tool(s) available.")
        // Only this server's tools go to the model: one from an earlier Go stays connected in
        // lab.mcp otherwise. (disconnect, not removeServer, which would forget its sign-in.)
        for id in lab.mcp.servers.keys where id != server.id { lab.mcp.disconnect(id) }  // ← SDK

        // 2 — download the model on first use
        if case .notDownloaded = lab.models.availability(for: modelID) {  // ← SDK
            stage = .downloadingModel(0)
            step("Downloading \(modelRepo) (first run only)…")
            if let preflight = try? await mlx.validate(modelRepo.trimmingCharacters(in: .whitespaces)), !preflight.passed {  // ← SDK (Inference)
                stage = .failed("That model didn't pass its check: \(preflight.detail ?? "unknown reason")."); return
            }
            do {
                for try await event in mlx.download(modelRepo.trimmingCharacters(in: .whitespaces)) {  // ← SDK (Inference)
                    if case .progress(_, _, let fraction) = event { stage = .downloadingModel(fraction) }
                }
                if let pin = mlx.effectivePin(for: modelRepo.trimmingCharacters(in: .whitespaces)) {  // ← SDK (Inference)
                    step("Pinned to version \(pin.revision.prefix(7)) (\(pin.source == .shipped ? "shipped with this app" : "the version you just downloaded")).")
                }
            } catch {
                stage = .failed("The model download failed: \(error.localizedDescription)"); return
            }
        }

        // 3 — run the pipeline inside the security-scoped access window
        stage = .running
        step("Working… this takes a few minutes.")
        let outcome = await FolderAccess.withFolderAccessAsync { root in
            await self.runPipeline(prompt: prompt, root: root, serverTools: server.tools, serverID: server.id)
        }
        stage = outcome ?? .failed("Couldn't open the folder you chose — pick it again.")
    }

    private func runPipeline(prompt: String, root: URL, serverTools: [MCPToolDescriptor], serverID: MCPServerID) async -> Stage {  // ← SDK
        // Offer the server's data tools from lab.mcp. Cap the count — a small model degrades past
        // ~8 tools; prefer names that look like "get a dataset" over admin/overview tools. A new
        // server's tools start disabled, so enable the chosen ones (and only those).
        let ranked = serverTools.sorted { lhs, rhs in Self.dataLikelihood(lhs.name) > Self.dataLikelihood(rhs.name) }
        let chosen = ranked.prefix(4).map(\.name)
        for tool in serverTools {
            lab.mcp.setToolEnabled(chosen.contains(tool.name), server: serverID, tool: tool.name)  // ← SDK
        }
        // File-backed: each data tool gets a `saveAs` argument that writes its raw result into the
        // chosen folder, so the dataset never enters the model's context. Only for this run —
        // the folder's security-scoped access ends with it.
        lab.mcp.setFileBackedOutput(                                 // ← SDK
            MCPFileBackedOutput(root: root, inlineCharacterLimit: 8_000,  // ← SDK
                                followUp: "load it into a table with loadTable, then query it with one sqlQuery"),
            server: serverID)
        defer { lab.mcp.setFileBackedOutput(nil, server: serverID) }  // ← SDK

        let tools: [any Tool] = [
            LoadTableTool(root: root),                               // ← SDK
            SQLQueryTool(root: root),                                // ← SDK
            DescribeJSONTool(root: root),                            // ← SDK
            CSVInfoTool(root: root),                                 // ← SDK
        ]

        let dataToolNames = chosen.joined(separator: ", ")
        let instructions = """
        You answer a data question by loading the pulled data into tables and running ONE SQL \
        query. You never write row data yourself.

        Run these steps in order, without asking for confirmation:

        1. Pick the ONE data tool whose result answers the question — from: \(dataToolNames) — and \
           call it with its `saveAs` argument set to "raw/data.json". Never call a data tool \
           without `saveAs`; the result is large. If the question needs a second dataset, pull \
           that too, to "raw/data2.json". For a paged source call it once per page with the same \
           `saveAs` path plus `saveAsAppend: true` until you have every page.
        2. loadTable  jsonPath "raw/data.json", a short tableName, recordsAt "" (let it find the \
           records). Do the same for any second file. Read each CREATE TABLE it returns — use \
           ONLY those column names. A nested array comes back as a child table \
           "<table>__<field>"; join it with "<child>.<table>_id = <table>.id".
        3. sqlQuery — ONE call: one SELECT, outputPath "out.csv". Standard SQLite. A numeric \
           range → BETWEEN. "top N" → ORDER BY … LIMIT N. For "highest / most <X> first" sort by \
           <X> itself DESC, never a rank column. Combine two tables → JOIN on the columns whose \
           sample values match. The moment it succeeds you are done — do NOT call sqlQuery again.
        4. csvInfo  path "out.csv"  — then reply in one sentence with the column names and the \
           row count. Do not print the rows.

        If a tool returns text starting with "Error:", read it, fix that one call, and retry it.
        """

        let session: LocalLMLabSession                               // ← SDK
        do {
            // effort: .off — skip the model's <think> pass. The Qwen3 family has the
            // template toggle; the pipeline is mechanical (pick a tool, name a table, write
            // one SELECT) so the reasoning trace buys nothing but latency.
            // SDK 3.0: with no authorizer a session is fail-closed, and the data server you connect here isn't marked
            // trusted, so its tools count as changes and would be denied. AIQL only reads (one SELECT per question) on a
            // server you added yourself, so it runs every call unasked, as before 3.0. An app that wants a prompt
            // passes a ConfirmingToolAuthorizer instead.
            session = try lab.makeSession(route: .local, tools: tools, instructions: instructions,  // ← SDK
                                          includeMCPTools: true, options: SessionOptions(effort: .off),  // ← SDK
                                          authorizer: AllowingToolAuthorizer())  // ← SDK
        } catch LocalLMLabError.mcp {                                // ← SDK
            return .failed("Couldn't read that server's tools — its data format isn't supported yet.")
        } catch {
            return .failed("Couldn't start the model: \(error.localizedDescription)")
        }
        defer { session.cancel() }                                   // ← SDK

        // Friendly progress from the session's tool-call side-channel.
        let stepTask = Task { @MainActor in
            for await event in session.events {                      // ← SDK
                switch event {
                case .toolCallStarted(_, let name, _):               // ← SDK
                    self.step(Self.friendlyStep(for: name))
                case .toolCallFinished(_, let name, let failed, _) where failed:  // ← SDK
                    self.step("  · \(Self.friendlyStep(for: name)) hit a snag — retrying")
                default:
                    break
                }
            }
        }
        defer { stepTask.cancel() }

        // The session's own turn method, not `languageModelSession.respond`: that escape hatch
        // skips the context-overflow retry, the MCP tool refresh and the host transcript.
        do {
            try await session.respond(to: "Question: \(prompt)\n\nBegin with step 1 now.")  // ← SDK
        } catch {
            return .failed(await GenerationErrorDescription.describe(error))  // ← SDK
        }

        // The result CSV. Instructions ask for "out.csv"; if a weak model wrote it somewhere
        // else, fall back to the most recently written .csv.
        var name = "out.csv"
        if (try? await WorkspaceAccess.readFile(in: root, path: "out.csv")) == nil,  // ← SDK (async throws in 2.0)
           let entries = try? await WorkspaceAccess.listFiles(in: root, subpath: nil) {  // ← SDK
            if let newest = entries
                .filter({ !$0.isDirectory && $0.name.hasSuffix(".csv") })
                .max(by: { ($0.modifiedDate ?? .distantPast) < ($1.modifiedDate ?? .distantPast) }) {
                name = newest.name
            }
        }
        guard let csv = try? await WorkspaceAccess.readFile(in: root, path: name) else {  // ← SDK
            return .failed("The model finished but didn't write a spreadsheet. Try rephrasing the request, or a larger model.")
        }
        step("Saved \(name).")
        return .done(fileName: name, csv: csv, folder: root)
    }

    // MARK: helpers

    static func describe(_ error: MCPServerError) -> String {        // ← SDK
        switch error {
        case .unreachable: return "the server could not be reached."
        case .malformedResponse: return "the server returned something unexpected."
        case .protocolMismatch: return "the server speaks a different MCP version."
        case .notConnected: return "not connected."
        case .toolNotFound: return "a tool went missing."
        case .serverError(let message): return message
        case .authorizationRequired: return "it needs you to sign in."
        case .credentialRejected: return "it rejected the saved sign-in."
        case .httpError(let status): return "it returned HTTP \(status)."
        case .oauthRegistrationNotSupported: return "it needs a manually configured OAuth client."
        case .responseTooLarge: return "the server's response was too large to read."
        @unknown default: return "\(error)"
        }
    }

    static func dataLikelihood(_ name: String) -> Int {
        let lower = name.lowercased()
        var score = 0
        for keyword in ["list", "search", "get_all", "contacts", "records", "rows", "dataset", "export", "find", "query", "items", "results", "countries", "people"] where lower.contains(keyword) {
            score += 2
        }
        for keyword in ["overview", "schema", "help", "meta", "config", "auth", "whoami", "status", "count"] where lower.contains(keyword) {
            score -= 2
        }
        return score
    }

    static func friendlyStep(for toolName: String) -> String {
        switch toolName {
        case "loadTable": return "Reading the data…"
        case "describeJson": return "Looking at how the data is organised…"
        case "sqlQuery": return "Building the spreadsheet…"
        case "csvInfo": return "Checking the result…"
        default: return "Fetching the data…"
        }
    }
}

// MARK: - UI

@available(macOS 27.0, *)
// … ContentView — elided (see the section intro)

// Handle aiql://oauth/callback through the AppDelegate, not SwiftUI's .onOpenURL — WindowGroup
// treats an open-URL event as a request for a new window (confirmed in plate-today: signing in
// brought back a second window). Same fix LocalLM Lab's own app uses.
@available(macOS 27.0, *)
private final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "aiql" {
            MCPOAuthRedirectListener.shared.handleRedirect(url)      // ← SDK
        }
    }
}

@available(macOS 27.0, *)
@main
struct AIQLApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AIQLModel()

    init() {
        // Distinct from LocalLM Lab's "locallmlab" and plate-today's "platetoday" schemes so the
        // callbacks don't collide if more than one is installed — matches Info.plist's
        // CFBundleURLTypes.
        MCPOAuthFlow.redirectURI = "aiql://oauth/callback"           // ← SDK
    }

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
        .windowResizability(.contentMinSize)
        .handlesExternalEvents(matching: [])
    }
}
```

**Tally**: 43 lines carry a marker (33 Core, 10 Inference). The model layer is the same ~7 lines as
`repo-qa-local` (`MLXModelProvider` / `LocalLMLab` / `route` / `availability` / `validate` /
`download` / `makeSession`, here with an `AllowingToolAuthorizer`), plus the supply-chain controls above: an `MLXModelTrustPolicy`
conformance (~5 lines), the `pinnedRevisions:` / `supplyChainPolicy:` / `pinStore:` arguments on
`MLXModelProvider`, and an `effectivePin(for:)` call that tells the user which version they got. The
MCP side is `lab.mcp.addServer`, `setToolEnabled` for the chosen four, and one
`setFileBackedOutput` (cleared when the run ends) — the server's tools need no wrapping. Four
data-verb `Tool`s (`LoadTableTool` / `SQLQueryTool` / `DescribeJSONTool` / `CSVInfoTool`) do the
mechanical work: `loadTable` stages a JSON records file into an ephemeral SQLite table, `sqlQuery`
runs exactly one read-only `SELECT` to a CSV, and `describeJson`/`csvInfo` are for discovery and
verification — the row data itself never passes through the model. The `instructions` string
doing the orchestration is the real work of this example; `WorkspaceAccess` reads the result back.

## `examples/vistanova`

*The app's SDK-facing code: `TavilySearchTool.swift`, `ModelStateStore` from `Persistence.swift`,
and `AppModel.swift` — 940 lines of code in the whole app (1,313 with comments), of which
`AppModel` is 367. The SwiftUI views, theme, settings screen
are plain SwiftUI/Foundation and omitted; elisions are marked
`// …`.*

A small search engine: type a topic and get five web pages about it, each with a short summary. Its two jobs use **two different local models**, because they carry different
risk: *search* needs a model that reliably calls a tool (Apple's on-device model by default);
*summarize* is pure text synthesis with no tool call, so it defaults to a downloaded MLX model,
`mlx-community/Qwen3-4B-4bit`, **shipped pinned to an exact commit** (`sdk-guide.md`
[Pinning, updating and cleaning up model versions](local-models-mlx.md#pinning-updating-and-cleaning-up-model-versions)).
The search runs through Tavily's hosted MCP server with a static API key (`authType: .pat`), via a
hand-written Path B `Tool`. Every session passes `authorizer: Self.searchOnly`, a
`ConfirmingToolAuthorizer` whose policy allows `tavily_search` and denies anything else:
`TavilySearchTool` is unrated, so the SDK counts it as a change, and since SDK 3.0 a session with
no authorizer would deny every search. Most of the interesting code is defensive: it never trusts a small
model to have actually called the tool, or to have produced a usable shape. Links both
`LocalLMLabSDKCore` and `LocalLMLabSDKInference`. Sandbox-free, ad-hoc signed (no entitlements).

*`Sources/VistaNova/TavilySearchTool.swift` — the whole file, 36 lines of code (54 with comments).*

```swift
// A hand-written (Path B) wrapper around Tavily's tavily_search, replacing the auto-assembled
// MCPTool this app used to rely on (includeMCPTools: true). Two things Path A can't give us:
//   1. max_results/search_depth pinned in Swift rather than hoped for via prompt instructions —
//      the model only ever chooses `query`.
//   2. Visibility into the actual query string the model sent, via `capture` — used to show what
//      was really searched (e.g. "yahoo early investors funding history") instead of just
//      re-printing the user's literal typed input as if that were the search term.

import Foundation
import FoundationModels
import LocalLMLabSDKCore                                              // ← SDK

/// Records the query argument each `tavily_search` call actually used. One instance per topic
/// thread's session — sequential turns overwrite it in place, always read right after the turn
/// that produced it.
actor SearchQueryCapture {
    private(set) var query: String?
    func record(_ query: String) { self.query = query }
}

struct TavilySearchTool: Tool {
    let name = "tavily_search"
    let description = "Search the web for a query and return ranked results with source URLs."

    @Generable
    struct Arguments {
        @Guide(description: "The web search query")
        let query: String
    }

    let manager: MCPServerManager                                     // ← SDK
    let serverID: MCPServerID                                         // ← SDK
    let capture: SearchQueryCapture

    func call(arguments: Arguments) async throws -> String {
        await capture.record(arguments.query)
        let result = await manager.callTool(                          // ← SDK
            server: serverID, tool: "tavily_search",
            arguments: [
                "query": .string(arguments.query),
                "max_results": .number(5),
                "search_depth": .string("basic"),
            ])
        switch result {
        case .success(let toolResult): return toolResult.renderedForModel   // ← SDK
        case .failure(let error): return "tavily_search failed: \(error)"
        }
    }
}

/// Searches only read, so several asked for at once run side by side. The SDK's own `MCPTool` says this from the server's
/// read-only label; a hand-written tool says it itself, or its calls wait for each other as changes do.
extension TavilySearchTool: ConcurrentTool {
    func runsConcurrently(for arguments: GeneratedContent) -> Bool { true }
}
```

*`Sources/VistaNova/Persistence.swift` — excerpt: only `ModelStateStore`.*

```swift

enum ModelStateStore {
    static func load() -> LocalLMLabState? {                          // ← SDK
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(LocalLMLabState.self, from: data)   // ← SDK
    }

    static func save(_ state: LocalLMLabState) {                      // ← SDK
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: url, options: .atomic)
    }
    // …
}
```

*`Sources/VistaNova/AppModel.swift` — excerpt; 367 lines of code (589 with comments).*

```swift
import FoundationModels
import LocalLMLabSDKCore                                              // ← SDK
import LocalLMLabSDKInference                                         // ← SDK (Inference)

@Generable
struct SearchResults {                                                // structured output, when the model can
    @Guide(description: "Exactly 5 distinct web pages that cover the topic")
    let pages: [WebPage]
}

@available(macOS 27, *)
@MainActor
@Observable
final class AppModel {
    let lab: LocalLMLab                                               // ← SDK
    /// The one MLX model this app has an opinion about is a *shipped pin*: exact commit, in code.
    /// Without it a fresh download tracks the repo's `main`, so its owner could swap the weights
    /// behind the same name and change what Summarize does, with no app release. Only a commit
    /// this app names can move it. A shipped pin that can't be fetched fails the download — it
    /// never falls back to `main`. Any other MLX model the user has on disk is not pinned by this
    /// app: it isn't downloaded here, so there's no first download to capture a pin from.
    private let mlxProvider = MLXModelProvider(pinnedRevisions: [    // ← SDK (Inference)
        AppModel.summaryModelRepo: AppModel.summaryModelRevision,
    ])

    var searchModel: ModelID = .system                                // ← SDK
    var summaryModel: ModelID = AppModel.defaultSummaryModel
    static let summaryModelRepo = "mlx-community/Qwen3-4B-4bit"
    /// Full 40-character Hugging Face commit hash, not a branch name. This is the
    /// commit the app's summaries were tried against; `main` was still at it on 2026-09-19. To
    /// adopt a newer version: review it, run Summarize against it, then change this hash — the
    /// repo and its commit move together, in a release.
    static let summaryModelRevision = "4dcb3d101c2a062e5c1d4bb173588c54ea6c4d25"
    static let defaultSummaryModel = ModelID(scheme: "mlx", rest: summaryModelRepo)!   // ← SDK

    init() {
        // …
        lab = LocalLMLab(configuration: .init(providers: [SystemModelProvider(), mlxProvider]))   // ← SDK / ← SDK (Inference)
        // The SDK's own persistence for exactly this (route map + residency + installed
        // records) — restore(from:) before reading the "search"/"summary" routes back, rather
        // than this app tracking either model choice as its own separate string.
        if let modelState = ModelStateStore.load() {
            lab.restore(from: modelState)                             // ← SDK — routes + installed records back
        }
        searchModel = lab.models.modelID(for: "search") ?? .system    // ← SDK
        summaryModel = lab.models.modelID(for: "summary") ?? Self.defaultSummaryModel   // ← SDK
        // …
    }

    /// For the "Web search model" picker only — a model actually ready to use right now. The
    /// summary picker uses `summaryModelOptions` instead, which also offers the (possibly not yet
    /// downloaded) default.
    var availableModels: [ModelID] {
        lab.models.knownModels.filter { lab.models.availability(for: $0).isAvailable }   // ← SDK
    }

    func selectSummaryModel(_ id: ModelID) {
        // …
        lab.models.route("summary", to: id)                           // ← SDK
        ModelStateStore.save(lab.snapshot())                          // ← SDK
    }

    // MARK: - Tavily (MCP)

    func connectTavily(apiKey: String) async -> String? {
        let result = await lab.mcp.addServer(                         // ← SDK
            url: tavilyURL, displayName: "Tavily", authType: .pat, patToken: apiKey)   // static key → Keychain
        // …persist only the server's non-secret shape; the key itself is in MCPPATStore
    }

    private func reconnectTavily(shape: PersistedTavilyServer) async {
        lab.mcp.restore(from: [MCPServerSnapshot(                     // ← SDK — no network, no key prompt
            id: tavilyServerID, url: tavilyURL, displayName: shape.displayName, authType: .pat
        )])
        let result = await lab.mcp.reconnect(tavilyServerID)          // ← SDK — pulls the key from the Keychain
        // …
    }

    // MARK: - Search

    private func searchCapability(_ id: ModelID) async -> ModelSearchCapability {
        guard id.scheme == "mlx" else { return ModelSearchCapability(toolCalling: true, guidedGeneration: true) }
        if let cached = capabilityCache[id] { return cached }
        let report = await mlxProvider.capabilityProbe(id)            // ← SDK (Inference)
        let capability = ModelSearchCapability(
            toolCalling: report.capabilities.contains(.toolCalling),          // ← SDK
            guidedGeneration: report.capabilities.contains(.guidedGeneration))   // ← SDK
        capabilityCache[id] = capability
        return capability
    }

    private func makeSearchSession(supportsGuidedGeneration: Bool) throws -> (LocalLMLabSession, SearchQueryCapture) {
        lab.models.route("search", to: searchModel)                   // ← SDK
        let capture = SearchQueryCapture()
        let tool = TavilySearchTool(manager: lab.mcp, serverID: tavilyServerID, capture: capture)   // ← SDK — lab.mcp IS an MCPServerManager
        let session = try makeSessionSuppressingThinking(
            route: "search", tools: [tool], instructions: /* … */, includeMCPTools: false)
        return (session, capture)
    }

    /// `effort: .off` is what actually suppresses a Qwen3-family model's `<think>…</think>` block
    /// (confirmed live: it was leaking straight into the Summarize output). As of SDK 1.0.0-RC.1
    /// this is a documented no-throw preference — a model that always reasons (DeepSeek-R1 and its
    /// distills) just keeps reasoning instead of failing the turn, so the try/catch fallback an
    /// earlier SDK version needed here is gone. (`ModelCapabilities.reasoningToggle` from
    /// `capabilityProbe(_:)` is available if a caller needs to know ahead of time whether `.off`
    /// will actually take effect — not needed here since we only use it best-effort.)
    private func makeSessionSuppressingThinking(route: RouteName, tools: [any Tool] = [], instructions: String, includeMCPTools: Bool) throws -> LocalLMLabSession {
        try lab.makeSession(route: route, tools: tools, instructions: instructions, includeMCPTools: includeMCPTools,   // ← SDK
                            options: .init(effort: .off), authorizer: Self.searchOnly)   // ← SDK  — every session gets the authorizer below
    }

    /// Who decides whether a tool call runs. `TavilySearchTool` is unrated, so the SDK counts it as
    /// a change (it sends the query out), and since SDK 3.0 a session with no authorizer denies
    /// those: every search would come back `DENIED`. Typing a query is the user asking for exactly
    /// that search, so the policy allows `tavily_search` without asking, and denies anything else.
    private static let searchOnly = ConfirmingToolAuthorizer(        // ← SDK
        channel: nil,
        policy: { call in
            call.origin == .host && call.toolName == "tavily_search"   // ← SDK  — the call's origin and name
                ? .allow : .deny(reason: "VistaNova only runs tavily_search")   // ← SDK
        },
        hostTools: .ask(atOrAbove: .read, by: .policy))               // ← SDK  — every host call goes to the policy

    private func attemptSearch(query: String, using session: LocalLMLabSession, supportsGuidedGeneration: Bool) async throws -> [SearchResultLink] {
        // Confirmed live: a model can answer a search query straight from its own training data
        // instead of calling tavily_search at all, despite explicit instructions not to (Qwen3,
        // Gemma, and Granite all did this for "who founded Yahoo?"). Watch the session's own
        // event stream for the tool actually starting, rather than trusting that a
        // plausible-looking response means it searched.
        var toolWasCalled = false
        let watcher = Task {
            for await event in session.events {                       // ← SDK
                if case .toolCallStarted(_, let name, _) = event, name == "tavily_search" {   // ← SDK
                    toolWasCalled = true
                }
            }
        }
        defer { watcher.cancel() }

        if supportsGuidedGeneration {
            do {
                // Guided generation (`generating:`) has no SDK turn method, so this one call stays on
                // Apple's session (`languageModelSession`, the escape hatch) — which also keeps the
                // guardrail-recovery below reading Apple's own error.
                let response = try await session.languageModelSession.respond(to: query, generating: SearchResults.self)   // ← SDK — a plain FoundationModels session
                guard toolWasCalled else { throw SearchParseError.toolNotCalled }
                return response.content.pages.map { /* … */ }
            } catch {
                // Apple's on-device guardrail can intercept a turn about a public figure/name
                // after the model already produced a fully valid SearchResults payload — the
                // session then throws instead of returning, but the JSON survives in the error's
                // own description (confirmed live: a "Muhammad Ali" search threw "The model
                // declined to respond: {...5 real results...}"). Recover it rather than dead-end
                // a turn that actually worked. (A recovered payload implies the tool did run —
                // those are Tavily's own real results embedded in the decline text.)
                if let recovered = await Self.recoverPages(from: error) { return recovered }
                throw error
            }
        } else {
            // No structured-output support on this model (see searchCapability(_:)) — a plain
            // String reply (the session's own turn method), parsed leniently for (title, url) pairs rather than
            // relying on the model to hit an exact format every time.
            let reply = try await session.respond(to: query)          // ← SDK — the session's own turn method
            // …
        }
    }

    private static func recoverPages(from error: Error) async -> [SearchResultLink]? {
        let description = await GenerationErrorDescription.describe(error)   // ← SDK — unwraps the underlying error
        // …strict JSON decode, then a lenient regex when the decline path drops quote characters
    }

    // MARK: - Summarize

    /// Pure text synthesis over snippets already in hand — no tool call, so none of the
    /// tool-calling reliability problems `search(...)` has to work around apply here. Finds the
    /// turn across every thread rather than taking a thread id, since callers only ever have the
    /// turn on screen.
    func summarize(turnID: UUID) async {
        // …
        if summaryModel.scheme == "mlx",
           !mlxProvider.installed.contains(where: { $0.id == summaryModel }) || incompleteDownloadRepoIDs.contains(summaryModel.rest) {   // ← SDK (Inference)
            guard await downloadSummaryModel() else { return }
        }
        // …
    }

    private func downloadSummaryModel() async -> Bool {
        // …
        for try await event in mlxProvider.download(repoID) {         // ← SDK (Inference) — downloads the PINNED commit
            if case .progress(_, _, let fraction) = event {           // ← SDK
                pendingDownload?.fraction = fraction
            } else if case .completed = event {                       // ← SDK
                incompleteDownloadRepoIDs.remove(repoID)
                return true
            }
        }
        // …
    }

    func cancelPendingDownload() {
        isUserCancelledDownload = true
        mlxProvider.cancelDownload(summaryModel.rest)                 // ← SDK (Inference) — aborts the real transfer
    }
}

}
```

**Tally**: of `AppModel`'s 367 lines of code, 37 touch the SDK directly (marked above; another 8 in
`TavilySearchTool` and `ModelStateStore`) — the rest is search-result parsing, thread bookkeeping
and state. **The pin is one parameter**
(`pinnedRevisions:` on `MLXModelProvider`) **plus two constants** — everything downstream
(`download`, `installed`, availability) then resolves the pinned commit without further code. What
the app *doesn't* need is as instructive: no `MLXFilePinStore` (captured pins record the commit of a
user's own first download, and this app only ever downloads the one model it pins), and no
`managedPinStore` (updating that model means shipping a new build). Compare `mlx-control-room`,
which shows both. The parts with no SDK line but the most hard-won behavior are the defensive
ones: the `session.events` watcher that rejects a turn where the tool was never called, the
capability probe that decides between `@Generable` output and a text parser, and the guardrail-
decline recovery. Path B (`TavilySearchTool`) costs 36 lines against `MCPTool`'s zero, and buys a
pinned `max_results` and the captured query.

## `examples/components-updates-demo`

*`Sources/UpdatesDemo/UpdatesDemoApp.swift` — 158 lines of code (182 with comments) — the whole file is shown below.*

The `LocalLMLabSDKComponents` views for **onboarding, updating and cleaning up** a downloaded model
([`sdk-guide.md`, "Components"](sdk-guide.md#components-prebuilt-swiftui-mcp-servers--the-model-layer)), driven by
**simulated** sources: short sleeps stand in for the network and for MLX, so every state of every view can be
reached on demand — a denied preflight, a download that fails part-way, a download that resolves to a different
commit than the app ships, an update with the host's pause point, a failed update, a fixed model that can't be
updated, and a versions list with a guarded Remove. It links only `Components` (and through it `Core`); it never
touches `MLXModelProvider`, which lives in `LocalLMLabSDKInference` and needs no import here.

That is the point of the design: these views are **provider-agnostic**. They own presentation and state and take plain
value types (`PreflightResult`, `InstalledModel`, `ModelUpdateOffer`, `ModelVersionRow`) and closures
(`ModelOnboardingSource`, `ModelUpdateActions`, the `list` / `remove` pair) that *you* supply. Here the closures fake
the work; in a real host they call `MLXModelProvider` — `validate`, `download`, `checkPinUpdate`,
`updatePin(_:to:beforeSwitch:)`, `snapshots(for:)`, `removeSnapshot(_:revision:)` — and
[`mlx-control-room`](#examplesmlx-control-room) is the companion that does exactly that.
`Components/README.md` has the ~40-line adapter.

```swift
import AppKit
import LocalLMLabSDKComponents                                    // ← Components
import LocalLMLabSDKCore                                          // ← SDK
import SwiftUI

// Every source here is simulated with short sleeps, so each state of each view can be reached on demand.

private let shippedCommit = "9eba008f65cdc8aee60201be10dcd0e7858455ce"
private let newerCommit = "ff1143e3a10547c9f2129e94ca37059b096b23f4"

@main
@available(macOS 27, *)
struct UpdatesDemoApp: App {
    init() {
        // Launched with `swift run` there is no app bundle, so macOS starts this as a background-style
        // process whose window can open behind the terminal. Claim regular-app status and come to the
        // front — only when it isn't one already (re-setting it logs "Task policy set failed"). Same as
        // mlx-control-room.
        if NSApplication.shared.activationPolicy() != .regular {
            NSApplication.shared.setActivationPolicy(.regular)
        }
        DispatchQueue.main.async { NSApplication.shared.activate() }
    }

    var body: some Scene {
        WindowGroup("Components: onboarding, updates, versions") {
            DemoView().frame(minWidth: 640, minHeight: 720)
        }
    }
}

// MARK: - Simulated sources

/// Onboarding source with switches for each way a flow can go wrong.
private struct Faults: Sendable {
    var denyPreflight = false
    var resolveDifferentCommit = false
    var failDownload = false
}

private func simulatedOnboardingSource(_ faults: Faults) -> ModelOnboardingSource {  // ← Components
    ModelOnboardingSource(                                        // ← Components
        validate: { repo in
            try await Task.sleep(for: .milliseconds(500))
            if faults.denyPreflight {
                return PreflightResult(failedStage: .trustPolicy, detail: "\(repo) isn't on this app's allow-list")  // ← SDK
            }
            return PreflightResult(detail: "qwen2 · ≈ 278 MB")    // ← SDK
        },
        download: { repo, report in
            for step in 0...10 {
                try await Task.sleep(for: .milliseconds(180))
                report(DownloadProgress(bytesReceived: Int64(step) * 27_800_000, totalBytes: 278_000_000, fraction: Double(step) / 10))  // ← SDK
                if faults.failDownload && step == 6 { throw LocalLMLabError.download(stage: "verify", underlying: nil) }  // ← SDK
            }
            return InstalledModel(                                // ← SDK
                id: ModelID(scheme: "mlx", rest: repo)!, repoID: repo,  // ← SDK
                resolvedRevision: faults.resolveDifferentCommit ? newerCommit : shippedCommit)
        })
}

/// A model that is on `shippedCommit`, with `newerCommit` on offer; failures switchable.
private final class SimulatedModel: @unchecked Sendable {
    private let lock = NSLock()
    private var _current = shippedCommit
    var failNextUpdate = false
    var current: String { lock.lock(); defer { lock.unlock() }; return _current }
    func set(_ commit: String) { lock.lock(); _current = commit; lock.unlock() }
}

private func simulatedActions(_ sim: SimulatedModel) -> ModelUpdateActions {  // ← Components
    ModelUpdateActions(                                           // ← Components
        check: {
            try await Task.sleep(for: .milliseconds(600))
            let current = sim.current
            return ModelUpdateOffer(                              // ← Components
                current: current, available: newerCommit,
                changes: current == newerCommit ? [] : [
                    ModelFileChange(path: "config.json", kind: .modified, oldSize: 1648, newSize: 1653),  // ← Components
                ])
        },
        apply: { revision, progress, beforeSwitch in
            for step in 0...10 {
                try await Task.sleep(for: .milliseconds(150))
                progress(Double(step) / 10)
            }
            if sim.failNextUpdate { sim.failNextUpdate = false; throw LocalLMLabError.download(stage: "cacheQuota", underlying: nil) }  // ← SDK
            try await beforeSwitch()          // the host's pause point, before anything changes
            try await Task.sleep(for: .milliseconds(300))
            sim.set(revision)
        })
}

// MARK: - Demo

@available(macOS 27, *)
private struct DemoView: View {
    @State private var faults = Faults()
    @State private var onboarding: ModelOnboardingModel?          // ← Components

    @State private var sim = SimulatedModel()
    @State private var userChosen: ModelUpdateModel               // ← Components
    @State private var builtIn: ModelUpdateModel                  // ← Components
    @State private var versions: ModelVersionsModel               // ← Components
    @State private var pauseNote = "idle"

    init() {
        let userSim = SimulatedModel()
        let builtInSim = SimulatedModel()
        _sim = State(initialValue: builtInSim)
        _userChosen = State(initialValue: ModelUpdateModel(       // ← Components
            actions: simulatedActions(userSim), ownership: .userChosen, currentRevision: shippedCommit))  // ← Components
        let built = ModelUpdateModel(                             // ← Components
            actions: simulatedActions(builtInSim), ownership: .developerOffered, currentRevision: shippedCommit)  // ← Components
        built.shippedRevision = shippedCommit                     // ← Components
        _builtIn = State(initialValue: built)
        _versions = State(initialValue: ModelVersionsModel(       // ← Components
            list: { [
                ModelVersionRow(revision: shippedCommit, isCurrent: false, freesBytes: 1_648, sharedBytes: 190_208_261),  // ← Components
                ModelVersionRow(revision: newerCommit, isCurrent: true, freesBytes: 1_653, sharedBytes: 190_208_261),  // ← Components
            ] },
            remove: { row in row.freesBytes }))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                section("1 · Onboarding a model") {
                    Text("Validate → Download → Pin. Try the switches, then Add.").font(.caption).foregroundStyle(.secondary)
                    Toggle("preflight denies the repo (trust policy)", isOn: $faults.denyPreflight)
                    Toggle("download resolves a different commit than the app ships", isOn: $faults.resolveDifferentCommit)
                    Toggle("download fails part-way", isOn: $faults.failDownload)
                    Button("Add mlx-community/gemma-3-270m-it-4bit") {
                        onboarding = ModelOnboardingModel(        // ← Components
                            requests: [ModelOnboardingRequest(    // ← Components
                                repoID: "mlx-community/gemma-3-270m-it-4bit", expectedRevision: shippedCommit)],
                            source: simulatedOnboardingSource(faults))
                        onboarding?.start()                       // ← Components
                    }
                    .disabled(onboarding?.isRunning == true)      // ← Components
                    if let onboarding {
                        ModelOnboardingView(model: onboarding, onFinished: { _ in self.onboarding = nil }, onDismiss: { self.onboarding = nil })  // ← Components
                    }
                }
                Divider()
                section("2 · A model you chose — you decide when to update") {
                    ModelUpdateView(model: userChosen)            // ← Components
                }
                Divider()
                section("3 · A built-in model — the developer's offer") {
                    Text("Pause point: \(pauseNote)").font(.caption).foregroundStyle(.secondary)
                    ModelUpdateView(model: builtIn)               // ← Components
                        .task {
                            builtIn.pauseInference = {            // ← Components
                                await MainActor.run { pauseNote = "waiting for in-flight requests to finish…" }
                                try await Task.sleep(for: .milliseconds(900))
                                await MainActor.run { pauseNote = "quiet — switching" }
                            }
                        }
                }
                Divider()
                section("4 · Something that can't be updated here") {
                    ModelUpdateView(model: ModelUpdateModel(      // ← Components
                        actions: simulatedActions(SimulatedModel()),
                        ownership: .fixed(reason: "Shipped with this app. It changes only with a new app version.")))  // ← Components
                }
                Divider()
                section("5 · Cleaning up old versions") {
                    ModelVersionsView(model: versions)            // ← Components
                }
            }
            .padding(24)
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content()
        }
    }
}
```

**Tally**: of the file's 158 non-comment/non-blank lines, 38 touch the SDK (marked above), and every one of them is a
`Components` type or a Core value type handed to one. Almost all of the rest is the *simulation* — the sleeps, the
fault switches, the state for each demo section. The seams to notice:

- **`ModelOnboardingSource(validate:download:)`** is where a real host plugs in the provider: `validate` returns a
  `PreflightResult` (a failure names its `.stage`, and nothing after it runs), `download` reports `DownloadProgress`
  and returns the `InstalledModel` whose `resolvedRevision` the **Pin** step checks against
  `ModelOnboardingRequest.expectedRevision`. Section 1's second switch makes the download resolve a different commit
  to show that check refusing.
- **`ModelUpdateActions(check:apply:)`**: `apply` has exactly the shape of `MLXModelProvider.updatePin(_:to:beforeSwitch:)`
  — download and verify, call `beforeSwitch` **once, before anything changes**, then switch, and a throw must leave the
  old version in place (section 2's failure switch).
- **`pauseInference`** is the host's half of that contract. The SDK moves the pin only after `beforeSwitch` returns, so
  the host uses the pause to stop new requests and wait for the in-flight one (`builtIn.pauseInference` above);
  `state == .switching` tells the UI to refuse new work.
- **`ModelUpdateOwnership`** (`.userChosen`, `.developerOffered`, `.fixed(reason:)`) changes what the view offers: a
  user's own model updates when they say so; a built-in one only to a commit the developer vouches for (and can be
  reverted to the shipped version); a fixed one shows the reason instead of a button.
- **`ModelVersionsModel(list:remove:)`** takes the versions on disk and a `remove` that returns the bytes freed. Note
  `freesBytes` versus `sharedBytes`: removing a version frees only the files no other version uses, which is what the
  SDK's `MLXCachedSnapshot` reports.

## `examples/mlx-control-room`

*`Sources/MLXControlRoom/MLXControlRoomApp.swift` — the view-model half (`ControlRoomModel` and the constants above
it), excerpted: 1,431 lines of code in the whole file (1,806 with comments), of which the SwiftUI views (`// MARK: - UI`,
about 857 lines) are plain SwiftUI and omitted. Elisions are marked `// …`.*

A control panel for an open-weight model on the Mac, with a gauge beside each tuning knob that shows what it changed. It also shows how a host app can **deploy models from Hugging Face without a "just download anything" approach**. Read it as one tour of `MLXModelProvider`'s
supply-chain and lifecycle surface ([`sdk-guide.md`, "The model layer"](local-models-mlx.md#pinning-updating-and-cleaning-up-model-versions)):

1. **Check before you fetch.** `validate(_:)` runs the preflight (`trustPolicy`, `repoReachable`, `mlxFormat`,
   `architectureSupported`, `sizeVsMemory`, `diskSpace`, `cacheQuota`) and names the stage that failed.
   `MLXSupplyChainPolicy` carries the host's `MLXModelTrustPolicy` (here a toy allow-list), the hash-verification
   switch, and an `MLXCacheLimits` cap.
2. **Pin every model to one exact version.** Three kinds of pin meet in `makeProvider`: `pinnedRevisions:` is the
   developer's **shipped** pin (code, never stored, always wins); `pinStore: MLXFilePinStore()` **captures** the commit
   of a user's own first download; `managedPinStore:` records a developer-vouched **runtime move** of a shipped pin.
   `effectivePin(for:)` says which is in force.
3. **Update deliberately.** `checkPinUpdate(_:to:)` previews what would change and downloads nothing;
   `updatePin(_:to:beforeSwitch:)` downloads and verifies the new commit, awaits the host's `beforeSwitch` (the pause
   point), moves the pin, and evicts — all or nothing. Rolling back is `updatePin(to: oldCommit)`. For a shipped model
   the target is a commit the developer's feed names (`HostUpdateFeed`), **never `main`**; the SDK has no feed and
   authenticating the answer is the host's job.
4. **Clean up.** `snapshots(for:)` lists every cached version with what removing it would actually free;
   `removeSnapshot(_:revision:)` refuses the current one. The SDK never prunes on its own.
5. **Tune and pair.** `SessionOptions` carries every knob into a real `GenerateParameters`;
   `pairDraftModel(_:with:)` / `pairAdapter(_:with:)` add a speed helper or a LoRA adapter, re-applied on each Run.
6. **Observe.** `residencyEventStream` is the residency log; the tokens/sec, repeat-rate and time-to-first-token
   gauges are measured off the live stream.

Links `LocalLMLabSDKCore` and `LocalLMLabSDKInference`. The README has a section per risk: what it is, what the
SDK does about it, and where to watch it happen.

```swift
import Foundation
import FoundationModels
import LocalLMLabSDKCore                                          // ← SDK
import LocalLMLabSDKInference                                     // ← SDK (Inference)
import SwiftUI

let controlRoomModelRepo = "mlx-community/Qwen2.5-0.5B-Instruct-4bit"

/// A model the "host developer" ships pinned at build time. In a real app this is a
/// compile-time constant chosen at curation time (does the fork support the architecture; does
/// it pass our own trust check); here it's the default model at the commit `main` resolved to
/// on 2026-09-18. Shipped pins live in code, never in the pin store, and always beat a captured
/// (captured) pin for the same repo.
struct ShippedModel {
    let repoID: String
    let revision: String
}

let shippedModel = ShippedModel(
    repoID: controlRoomModelRepo, revision: "a5339a4131f135d0fdc6a5c8b5bbed2753bbe0f3")

/// A second built-in model, shipped pinned at the version **this build** of the app was released with
/// — deliberately *not* the newest: its developer has since reviewed a newer commit and offers it
/// through an update feed (below), so the app can move to it **without a new app release**
/// (host-managed pin updates). `gemma-3-270m-it-4bit`'s last two
/// commits differ only in `config.json` (1648 -> 1653 bytes).
let smallModel = ShippedModel(
    repoID: "mlx-community/gemma-3-270m-it-4bit", revision: "9eba008f65cdc8aee60201be10dcd0e7858455ce")

/// What a *later* build of the app would ship for `smallModel` — used by "Simulate a newer app build".
let smallModelNextBuildRevision = "ff1143e3a10547c9f2129e94ca37059b096b23f4"

/// Stand-in for the **developer's update feed**: which commit of each built-in model the developer has
/// reviewed and vouches for. In a real app this is an authenticated request to the developer's server
/// (or an MDM push); the SDK has no feed and takes no view on where the commit comes from — the host
/// names an explicit commit hash, and *authenticating that answer is the host's job*. It is never
/// "latest main": an unreviewed version must not replace the vetted one.
enum HostUpdateFeed {
    static let vouchedCommits: [String: String] = [
        smallModel.repoID: "ff1143e3a10547c9f2129e94ca37059b096b23f4",
    ]

    static func latest() async throws -> [String: String] {
        try await Task.sleep(for: .milliseconds(400))   // "the network"
        return vouchedCommits
    }
}

@available(macOS 27.0, *)
@MainActor
final class ControlRoomModel: ObservableObject {
    // …knob state (@Published temperature, topP, seed, topK, minP, repetition…), gauges…

    private var mlx: MLXModelProvider?                            // ← SDK (Inference)
    private var lab: LocalLMLab?                                  // ← SDK
    private var residencyTask: Task<Void, Never>?

    deinit { residencyTask?.cancel() }

    private func log(_ event: ResidencyEvent) {                   // ← SDK (Inference)
        let stamp = Date().formatted(date: .omitted, time: .standard)
        switch event {
        case .warmed(let id):
            residencyLog.append("\(stamp)  ⬤ warmed  \(id)")
        case .evicted(let id, let reason):
            residencyLog.append("\(stamp)  ○ evicted \(id) (\(reason))")
        case .loadProgress(let id, let fraction):
            residencyLog.append("\(stamp)  ↻ load \(id) \(Int(fraction * 100))%")
        @unknown default:
            residencyLog.append("\(stamp)  ? unrecognized residency event")
        }
    }

    var options: SessionOptions {                                 // ← SDK
        SessionOptions(                                           // ← SDK
            effort: suppressThinking ? .off : nil,
            temperature: temperature,
            topP: topP,
            maxOutputTokens: maxOutputTokens,
            seed: useFixedSeed ? UInt64(seed) : nil,
            topK: topK > 0 ? Int(topK) : nil,
            minP: minP > 0 ? minP : nil,
            repetitionPenalty: useRepetitionPenalty ? repetitionPenalty : nil,
            repetitionContextSize: useRepetitionPenalty ? Int(repetitionContextSize) : nil,
            prefillStepSize: usePrefillStepSize ? Int(prefillStepSize) : nil)
    }

    private func run(_ prompt: String) async {
        guard let lab else { return }
        applyPairing()
        let pairedThisRun = pairingEnabled
        state = .working
        do {
            let currentOptions = options
            let session = try lab.makeSession(route: .local, options: currentOptions)  // ← SDK
            let start = Date()
            var firstChunkAt: Date?
            var wordCount = 0
            for try await partial in session.streamResponse(to: prompt) {  // ← SDK
                if firstChunkAt == nil, !partial.isEmpty { firstChunkAt = Date() }
                lastOutput = partial
                wordCount = partial.split(separator: " ").count
            }
            let elapsed = Date().timeIntervalSince(start)
            tokensPerSecond = elapsed > 0 ? Double(wordCount) / elapsed : nil
            if activePreset != nil, let rate = tokensPerSecond {
                if pairedThisRun { lastRateWithPairing = rate } else { lastRateWithoutPairing = rate }
            }
            repeatRate = Self.trigramRepeatRate(lastOutput)
            timeToFirstTokenMS = firstChunkAt.map { $0.timeIntervalSince(start) * 1000 }

            if let fixedSeed = currentOptions.seed {
                if let previous = previousRun, previous.prompt == prompt, previous.seed == fixedSeed {
                    deterministic = previous.output == lastOutput
                } else {
                    deterministic = nil
                }
                previousRun = (prompt: prompt, seed: fixedSeed, output: lastOutput)
            } else {
                previousRun = nil
                deterministic = nil
            }
            state = .ready
        } catch {
            state = .failed("Generation failed: \(error.localizedDescription)")
        }
    }


    /// Captured pins live in the SDK's `MLXFilePinStore` — a JSON file in Application
    /// Support, outside the Hugging Face cache (whose `remove(_:)` wipes a repo's whole directory,
    /// `refs/` included). The provider reads it at download time and captures into it on first
    /// sight; this app does none of that by hand.
    private let pinStore = MLXFilePinStore()                      // ← SDK (Inference)
    /// Runtime advances of *shipped* pins (an update from the developer's feed) live here, each saved with
    /// the build-time pin it was made against — so an update survives a relaunch, but a newer app build
    /// (a different build-time pin) discards it and the developer's newer choice wins.
    private let managedPinStore = MLXFileManagedPinStore()        // ← SDK (Inference)

    // …
    /// The `beforeSwitch` hook: the SDK has downloaded and verified the new version and is about to
    /// move the pin. Stop new runs, let the one in flight finish, then return.
    private func pauseInferenceForSwitch() async throws {
        inferencePaused = true
        onboardingLogLine("update downloaded and verified — pausing inference to switch")
        while state == .working { try await Task.sleep(for: .milliseconds(100)) }
    }
    /// The commit the repo was on before the last update — what **Roll back** returns to. The old
    /// snapshot is still in the Hugging Face cache, so rolling back needs no download.
    @Published private(set) var rollbackRevision: String?

    /// Which kind of pin the active single model is on, if it can be updated here at all:
    /// - `.captured` — the user's own choice; the user decides, and the target is whatever `main` is now;
    /// - `.shipped` — a built-in model **the developer's feed vouches for**: the target is the commit
    ///   the feed names, never `main`. A shipped model the feed doesn't mention can't be updated here
    ///   (the recommended model and both pairs: a new app version moves them).
    var updatablePinSource: MLXPinSource? {                       // ← SDK (Inference)
        guard case .single(let repo) = activeLaunch, let pin = mlx?.effectivePin(for: repo) else { return nil }  // ← SDK (Inference)
        switch pin.source {
        case .captured: return .captured
        case .shipped: return HostUpdateFeed.vouchedCommits[repo] != nil ? .shipped : nil
        @unknown default: return nil
        }
    }

    var pinUpdatable: Bool { updatablePinSource != nil }

    /// A built-in model the developer's feed has already moved past what this build shipped.
    var activeIsRuntimeOverride: Bool {
        guard case .single(let repo) = activeLaunch else { return false }
        return mlx?.effectivePin(for: repo)?.isRuntimeOverride ?? false  // ← SDK (Inference)
    }

    /// What this app build shipped for the active model — the "back to the version this app shipped" target.
    var activeBuildTimeRevision: String? {
        guard case .single(let repo) = activeLaunch else { return nil }
        return mlx?.buildTimePin(for: repo)                       // ← SDK (Inference)
    }

    func checkForPinUpdate() {
        guard pinUpdatable, !isPinUpdateBusy, let mlx, case .single(let repo) = activeLaunch else { return }
        pinUpdate = .checking
        let source = updatablePinSource
        Task {
            do {
                // A shipped model is only ever checked against a commit the developer's feed names —
                // the user's click triggers the check, the developer vouches for the version.
                let target: String? = source == .shipped ? try await HostUpdateFeed.latest()[repo] : nil
                let check = try await mlx.checkPinUpdate(repo, to: target)  // ← SDK (Inference)
                pinUpdate = check.isUpToDate ? .upToDate : .available(check)
                onboardingLogLine("update check \(repo): " + (check.isUpToDate ? "up to date" : "\(check.changes.count) file(s) differ"))
            } catch {
                pinUpdate = .failed(error.localizedDescription)
            }
        }
    }

    /// Moves the pin to `revision` (the checked-for latest, or the rollback target).
    private func movePin(to revision: String?, previous: String) {
        guard pinUpdatable, !isPinUpdateBusy, let mlx, case .single(let repo) = activeLaunch else { return }
        pinUpdate = .updating(0)
        Task {
            defer { inferencePaused = false }
            do {
                for try await event in mlx.updatePin(repo, to: revision, beforeSwitch: {  // ← SDK (Inference)
                    // Strong on purpose: this runs inside the update's own Task, which already holds the
                    // model, and the update is short-lived.
                    try await self.pauseInferenceForSwitch()
                }) {
                    switch event {
                    case .progress(_, _, let fraction): pinUpdate = .updating(fraction)
                    case .completed(let model):
                        activePins = [ActivePin(repo: repo, revision: model.resolvedRevision)]  // ← SDK
                        rollbackRevision = model.resolvedRevision == previous ? nil : previous  // ← SDK
                        onboardingLogLine("pin for \(repo): \(previous.prefix(12))… → \(model.resolvedRevision.prefix(12))…")  // ← SDK
                    @unknown default: break
                    }
                }
                refreshCapturedPins()
                refreshSnapshots()
                pinUpdate = .upToDate
            } catch {
                // Atomic: a failed update left the old pin and the old files exactly as they were.
                pinUpdate = .failed("\(error.localizedDescription) — still pinned to \(previous.prefix(12))…")
            }
        }
    }

    func refreshSnapshots() {
        guard let mlx else { snapshots = []; return }
        snapshots = activeRepos.flatMap { mlx.snapshots(for: $0) }  // ← SDK (Inference)
    }

    func removeSnapshot(_ snapshot: MLXCachedSnapshot) {          // ← SDK (Inference)
        guard let mlx else { return }
        do {
            let freed = try mlx.removeSnapshot(snapshot.repoID, revision: snapshot.revision)  // ← SDK (Inference)
            onboardingLogLine("removed \(snapshot.repoID)@\(snapshot.revision.prefix(12))… — freed \(ByteCountFormatter.string(fromByteCount: freed, countStyle: .file))")
        } catch {
            onboardingLogLine("could not remove that version: \(error.localizedDescription)")
        }
        refreshSnapshots()
    }

    /// Toy `MLXModelTrustPolicy`: the free-text picker is limited to
    /// mlx-community/*, plus the exact artifacts this app itself ships (a curated adapter lives
    /// in another namespace — a real host's allow-list would name it too).
    private struct AllowMLXCommunityOrShipped: MLXModelTrustPolicy {  // ← SDK (Inference)
        let shippedRepoIDs: Set<String>
        func evaluate(repoID: String) async -> MLXModelTrustDecision {
            repoID.hasPrefix("mlx-community/") || shippedRepoIDs.contains(repoID)
                ? .allow
                : .deny(reason: "this demo only allow-lists mlx-community/* and this app's shipped artifacts — try a different namespace to see it denied")
        }
    }

    /// A fresh provider every call, seeded from the persisted pin store exactly as it would be
    /// after an app relaunch. A speed pair's base and draft are one resident unit in the SDK, so the
    /// default `residentModelLimit` is enough — this used to pass 2 for a speed pair as a workaround.
    private func makeProvider(for launch: Launch) -> MLXModelProvider {  // ← SDK (Inference)
        return MLXModelProvider(                                  // ← SDK (Inference)
            pinnedRevisions: shippedPins(for: launch),            // ← SDK (Inference)
            supplyChainPolicy: MLXSupplyChainPolicy(              // ← SDK (Inference)
                verification: verificationEnabled ? .enabled : .disabled,
                trustPolicy: AllowMLXCommunityOrShipped(shippedRepoIDs: Set(allShipped.map(\.repoID))),
                cacheLimits: cacheCapEnabled
                    ? MLXCacheLimits(maxTotalCacheBytes: Int64(cacheCapMB * 1_000_000))  // ← SDK (Inference)
                    : .default),
            pinStore: pinStore,                                   // ← SDK (Inference)
            managedPinStore: managedPinStore)                     // ← SDK (Inference)
    }

    private func prepare(_ launch: Launch) async {
        let holdForAcknowledgement = isRedownloadFlow
        preps = launch.artifacts
        let provider = makeProvider(for: launch)
        var pins: [ActivePin] = []
        var source: PinSource = .shipped

        for index in preps.indices {
            let repo = preps[index].repoID
            guard ModelID(scheme: "mlx", rest: repo) != nil else {  // ← SDK
                preps[index].validate = .failed("\"\(repo)\" isn't a valid repo id — expected namespace/name")
                return
            }

            // 1. validate — an adapter repo has no model config.json, so the architecture check
            // doesn't apply; the trust policy still runs, at download.
            if preps[index].isAdapter {
                preps[index].validate = .done("adapter repo — no architecture check; trust policy applies at download")
            } else {
                preps[index].validate = .running
                do {
                    let result = try await provider.validate(repo)  // ← SDK (Inference)
                    if let stage = result.failedStage {           // ← SDK
                        preps[index].validate = .failed("failed at .\(stage.rawValue) — \(result.detail ?? "")")
                        onboardingLogLine("validate \(repo): failed at .\(stage.rawValue)")
                        return
                    }
                    preps[index].validate = .done(result.detail ?? "passed")
                    onboardingLogLine("validate \(repo): passed")
                } catch {
                    preps[index].validate = .failed(error.localizedDescription)
                    return
                }
            }

            // 2. download (a cache hit completes immediately)
            // Where a pin stands *before* this download: a captured pin means this is a reuse, none
            // means the download itself is about to capture one.
            let priorPin = provider.effectivePin(for: repo)       // ← SDK (Inference)
            preps[index].download = .running
            preps[index].progress = 0
            var revision: String?
            do {
                for try await event in provider.download(repo) {  // ← SDK (Inference)
                    switch event {
                    case .progress(_, _, let fraction):
                        preps[index].progress = fraction
                    case .completed(let model):
                        revision = model.resolvedRevision         // ← SDK
                    @unknown default:
                        break
                    }
                }
            } catch {
                preps[index].progress = nil
                preps[index].download = .failed(error.localizedDescription)
                onboardingLogLine("download \(repo) failed: \(error.localizedDescription)")
                return
            }
            preps[index].progress = nil
            guard let revision else {
                preps[index].download = .failed("download finished without a resolved revision")
                return
            }
            preps[index].download = .done("verified" + (verificationEnabled ? "" : " (hash check off)"))

            // 3. pin — the provider applied and (for an unpinned repo) captured it during the
            // download; here we just confirm what landed matches, and say where it came from.
            preps[index].pin = .running
            guard let pin = provider.effectivePin(for: repo) else {  // ← SDK (Inference)
                preps[index].pin = .failed("no pin was recorded for \(repo) — refusing to continue")
                onboardingLogLine("no pin for \(repo) after download")
                return
            }
            guard revision == pin.revision else {
                preps[index].pin = .failed(
                    "resolved \(revision.prefix(12))… but pinned \(pin.revision.prefix(12))…")
                onboardingLogLine("pin mismatch for \(repo) — refusing to continue")
                return
            }
            switch pin.source {
            case .shipped:
                preps[index].pin = .done("verified against shipped pin \(revision.prefix(12))…")
                onboardingLogLine("pinned \(repo)@\(revision.prefix(12))… (shipped pin verified)")
            case .captured:
                let isNew = priorPin == nil
                source = isNew ? .captured : .reused
                preps[index].pin = .done(
                    isNew ? "captured \(revision.prefix(12))… → pin store" : "reused pin \(revision.prefix(12))…")
                onboardingLogLine(
                    "pinned \(repo)@\(revision.prefix(12))… (\(isNew ? "new pin captured" : "existing pin honored"))")
            @unknown default:
                preps[index].pin = .done("pinned at \(revision.prefix(12))…")
            }
            pins.append(ActivePin(repo: repo, revision: revision))
        }

        refreshCapturedPins()
        if holdForAcknowledgement {
            pendingActivation = PendingActivation(provider: provider, launch: launch, pins: pins, source: source)
        } else {
            activate(provider: provider, launch: launch, pins: pins, source: source)
        }
    }

    private func activate(provider: MLXModelProvider, launch: Launch, pins: [ActivePin], source: PinSource) {  // ← SDK (Inference)
        guard let id = ModelID(scheme: "mlx", rest: launch.baseRepo) else { return }  // ← SDK
        residencyTask?.cancel()
        residencyLog.removeAll()
        resetGauges()
        mlx = provider
        let newLab = LocalLMLab(configuration: .init(providers: [provider]))  // ← SDK
        newLab.models.route(.local, to: id)                       // ← SDK
        lab = newLab
        activeLaunch = launch
        activeRepo = launch.baseRepo
        activePins = pins
        pinSource = source
        let stream = provider.residencyEventStream                // ← SDK (Inference)
        residencyTask = Task { [weak self] in
            guard let stream else { return }
            for await event in stream {
                self?.log(event)
            }
        }
        switch launch {
        case .single:
            activePreset = nil
            suggestedPrompt = nil
        case .pairing(let preset):
            activePreset = preset
            applyPresetDefaults(preset)
        }
        pinUpdate = .idle
        rollbackRevision = nil
        refreshSnapshots()
        pairingEnabled = false
        lastRateWithoutPairing = nil
        lastRateWithPairing = nil
        applyPairing()
        state = .idle
        phase = .ready
    }

    /// Re-applied on every Run — the live on/off switch.
    private func applyPairing() {
        guard let mlx, let preset = activePreset else { return }
        switch preset.kind {
        case .speedHelper(let numDraftTokens):
            mlx.pairDraftModel(                                   // ← SDK (Inference)
                pairingEnabled
                    ? SpeculativeDecodingSpec(draftRepoID: preset.companion.repoID, numDraftTokens: numDraftTokens)  // ← SDK (Inference)
                    : nil,
                with: preset.base.repoID)
        case .adapter:
            mlx.pairAdapter(                                      // ← SDK (Inference)
                pairingEnabled ? AdapterSpec(source: .huggingFace(repoID: preset.companion.repoID)) : nil,  // ← SDK (Inference)
                with: preset.base.repoID)
        }
    }
    // …
}
```

**Tally**: of the excerpt's SDK-facing lines, 47 carry a marker — and the *shape* is more useful than the count. The
supply-chain policy is **one argument** to `MLXModelProvider` (`supplyChainPolicy:`) plus a small protocol
conformance; pinning is **three** (`pinnedRevisions:`, `pinStore:`, `managedPinStore:`); an update is **one** call
(`updatePin`) whose `beforeSwitch` closure is the only thing the host writes to keep it safe; cleanup is **two**
(`snapshots`, `removeSnapshot`); a pairing is **one** call per kind. Everything else is the host's own: the update feed
and how it is authenticated, the pause loop (`pauseInferenceForSwitch` refuses new runs and waits for the running one),
the allow-list, the knob state, and the gauges. Compare [`components-updates-demo`](#examplescomponents-updates-demo),
which puts a ready-made `Components` UI on the same flows, and [`vistanova`](#examplesvistanova), which shows the
minimal end (one `pinnedRevisions:` and nothing else). The one thing worth copying verbatim is
`AllowMLXCommunityOrShipped`: an allow-list keyed on `mlx-community/` plus the exact artifacts the app itself ships,
because a curated adapter lives in a different namespace.

## `examples/mcp-chat`

*948 lines of code across 4 files (1,149 with comments). `ChatModel.swift`, `WidgetSlot.swift`
and `MCPChatApp.swift` are below in full; from `ChatViews.swift` the views that read the SDK are
shown and the plain-SwiftUI ones (bubbles, composer, settings, the first-run screen) are elided,
marked `// …`.*

A chat with a local model that can use your MCP servers; when a tool comes with a server's own interactive view, such as Todoist's task list, the view appears in the conversation. A server's interactive view is an **MCP App**
([`mcp-guide.md`, "MCP Apps"](mcp-guide.md#mcp-apps-showing-a-servers-interactive-views)).
The model never asks for a view: it calls a tool, and if the tool's listing names a view, the app
draws it under the call. Three SDK pieces carry the app:

- **`session.hostTranscript`** is the whole conversation UI — user bubbles, tool-call rows (live
  records with the full result), the streaming reply, reasoning split from the answer
  ([Building a chat app](sdk-guide.md#building-a-chat-app--hosttranscript-streamresponse-turncontext)).
  The view never touches Apple's transcript.
- **`LocalLMLabSDKMCPAppsHost`** renders a view in a sandboxed web view, routes the view's own
  tool calls back through the session (so they meet the same approval as the model's), keeps a
  few views live and the rest as snapshots, and caches each view by hash so it comes back after a
  relaunch. Everything marked `// ← SDK (MCPAppsHost)` is that package — open source, built on
  Core's public API.
- **`lab.mcp` + `Components`**: the one MCP manager, set up to declare MCP Apps support; the
  server list (with each server's trust and approval) and the approval sheet are prebuilt views.

Links `LocalLMLabSDKCore`, `LocalLMLabSDKInference`, `LocalLMLabSDKComponents` and
`LocalLMLabSDKMCPAppsHost`. App Sandbox with outbound network only.

### `Sources/MCPChat/ChatModel.swift`

The app's state: the lab, the session, the server list, the widget cache and pool. Note what
isn't here: no tool list is rebuilt when the user turns a tool on (a session follows `lab.mcp` on
its own), no approval policy (each server's trust and approval live on `lab.mcp`, set from the
server list), no `<think>` parsing (`hostTranscript` splits it). A new session is made only when
the user switches models — carrying both the model's memory and the transcript over.

SDK 3.0 sessions without an `authorizer:` fail closed, so every session gets one
`ConfirmingToolAuthorizer`: it follows each server's trust and approval and asks the user through
the approval sheet. The saved server list is the SDK's own `MCPServerSnapshot` per server
(`manager.snapshot()` / `manager.restore(from:)`), with the older `servers.v1` list migrated once.

```swift
import AppKit
import Combine
import Foundation
import FoundationModels
import LocalLMLabSDKComponents   // ← Components
import LocalLMLabSDKCore   // ← SDK
import LocalLMLabSDKInference   // ← SDK (Inference)
import LocalLMLabSDKMCPAppsHost   // ← SDK (MCPAppsHost)

// The model this app routes to by default, pinned to the commit it was tried against (see
// workspace-buddy-local for why a revision is pinned).
let qwenRepo = "mlx-community/Qwen3-8B-4bit"
let qwenRevision = "545dc4251c05440727734bcd94334791f6ab0192"

extension RouteName {   // ← SDK
    static let chat: RouteName = "chat"   // ← SDK
}

enum ChatModelChoice: String, CaseIterable, Identifiable {
    case qwen3
    case apple

    var id: String { rawValue }
    var title: String {
        switch self {
        case .qwen3: "Qwen3 8B (MLX, local)"
        case .apple: "Apple on-device model"
        }
    }
    var modelID: ModelID {
        switch self {
        case .qwen3: ModelID(scheme: "mlx", rest: qwenRepo)!   // ← SDK
        case .apple: .system
        }
    }
}

/// App settings (Settings window). Read where they are used, so a change applies from the next
/// turn without restarting.
enum ChatSettings {
    static let modelKey = "model"
    /// Whether a reopened conversation continues with the model's memory of it. Off: the user still
    /// sees the earlier conversation, but the model starts fresh (and nothing the model saw is
    /// written to disk).
    static let rememberKey = "rememberConversation"
    static let widgetMessagesKey = "allowWidgetMessages"
    static let widgetContextKey = "allowWidgetContext"
    static let liveWidgetsKey = "liveWidgetLimit"
    static let clockToolKey = "clockTool"

    static func register() {
        UserDefaults.standard.register(defaults: [
            modelKey: ChatModelChoice.qwen3.rawValue,
            rememberKey: true,
            widgetMessagesKey: false,
            widgetContextKey: true,
            liveWidgetsKey: 3,
            clockToolKey: true,
        ])
    }

    static var model: ChatModelChoice {
        ChatModelChoice(rawValue: UserDefaults.standard.string(forKey: modelKey) ?? "") ?? .qwen3
    }
    static var remember: Bool { UserDefaults.standard.bool(forKey: rememberKey) }
    static var allowWidgetMessages: Bool { UserDefaults.standard.bool(forKey: widgetMessagesKey) }
    static var allowWidgetContext: Bool { UserDefaults.standard.bool(forKey: widgetContextKey) }
    static var liveWidgets: Int { max(1, UserDefaults.standard.integer(forKey: liveWidgetsKey)) }
    static var clockTool: Bool { UserDefaults.standard.bool(forKey: clockToolKey) }
}

@MainActor
final class ChatModel: ObservableObject {
    enum Status: Equatable {
        /// The chosen model is not ready (e.g. Qwen3 is not downloaded yet).
        case needsModel
        case downloading(Double)
        case ready
        case responding
    }

    let manager: MCPServerManager
    let servers: MCPServerManagerObservable   // ← Components
    let toolConfirm = ToolConfirmationPresenter()   // ← Components
    let widgetCache = MCPAppWidgetCache()   // ← SDK (MCPAppsHost)
    let pool = MCPAppViewPool(limit: ChatSettings.liveWidgets)   // ← SDK (MCPAppsHost)

    @Published private(set) var session: LocalLMLabSession?
    @Published private(set) var status: Status = .needsModel
    @Published private(set) var modelChoice = ChatSettings.model
    /// Set when a conversation was reopened without the model's memory: turns up to this one were
    /// not given to the model.
    @Published private(set) var memoryBoundaryTurn: Int?
    @Published var errorMessage: String?
    @Published var showServers = false
    /// One authorizer for every session. It follows each server's trust and tool approval, which
    /// the user sets per server in the server list (Components' picker), and remembers a widget's
    /// answers; a session made after a model switch keeps them.
    private let authorizer: ConfirmingToolAuthorizer   // ← SDK

    // Development only: MCPCHAT_MODEL_CACHE points at an existing Hugging Face cache, so a build
    // without App Sandbox (SANDBOX=0 packaging/build-and-sign.sh) can skip the download. A
    // sandboxed build can't read outside its container and downloads into it.
    private let mlx = MLXModelProvider(   // ← SDK (Inference)
        cacheDirectory: ProcessInfo.processInfo.environment["MCPCHAT_MODEL_CACHE"].map { URL(fileURLWithPath: $0) },
        residentModelLimit: 1, pinnedRevisions: [qwenRepo: qwenRevision])
    private let lab: LocalLMLab
    private let store = ConversationStore()
    private var sessionSignature: String?
    private var cancellables: Set<AnyCancellable> = []

    static let instructions = """
        You are a helpful assistant in a chat app. Use the tools you have when the user asks about \
        their data or asks you to change it. Some tools also show the user an interactive view of \
        the result; when one does, keep your reply short and do not repeat what the view shows.
        """

    init() {
        ChatSettings.register()
        // The lab makes the one MCP manager (`lab.mcp`). Declare MCP Apps support so servers that
        // gate their widgets on it offer them.
        let lab = LocalLMLab(configuration: .init(   // ← SDK
            providers: [mlx, SystemModelProvider()],   // ← SDK
            mcp: MCPSettings(handlers: MCPClientHandlers().advertisingMCPApps())))   // ← SDK — MCPSettings; ← SDK (MCPAppsHost) — .advertisingMCPApps()
        self.lab = lab
        self.manager = lab.mcp   // ← SDK
        self.servers = MCPServerManagerObservable(core: lab.mcp)   // ← Components
        authorizer = ConfirmingToolAuthorizer(channel: toolConfirm)   // ← SDK
        modelChoice = ChatSettings.model
        lab.models.route(.chat, to: modelChoice.modelID)   // ← SDK
    }

    // MARK: launch

    func start() async {
        await restoreServers()
        refreshModelStatus()
        if status == .ready { openSavedConversation() }

        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.settingsChanged() }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.save() } }
            .store(in: &cancellables)
    }

    private func refreshModelStatus() {
        switch lab.models.availability(for: modelChoice.modelID) {   // ← SDK
        case .available: if status != .responding { status = .ready }
        default: status = .needsModel
        }
    }

    var modelUnavailableReason: String? {
        switch lab.models.availability(for: modelChoice.modelID) {   // ← SDK
        case .available, .notDownloaded: nil
        case .needsCredential: "This model needs a credential."
        case .unavailable(_, let detail): detail
        @unknown default: "This model is not available."
        }
    }

    func downloadModel() async {
        guard modelChoice == .qwen3, status == .needsModel else { return }
        status = .downloading(0)
        do {
            if let preflight = try? await mlx.validate(qwenRepo), !preflight.passed {   // ← SDK (Inference)
                throw ChatError("This Mac can't run \(qwenRepo): \(preflight.detail ?? "pre-flight failed").")
            }
            for try await event in mlx.download(qwenRepo) {   // ← SDK (Inference)
                if case .progress(_, _, let fraction) = event { status = .downloading(fraction) }
            }
        } catch {
            errorMessage = "Download failed: \(error.localizedDescription)"
        }
        status = .needsModel
        refreshModelStatus()
        if status == .ready, session == nil { openSavedConversation() }
    }

    private func settingsChanged() {
        pool.limit = ChatSettings.liveWidgets   // ← SDK (MCPAppsHost)
        if !ChatSettings.remember { store.forgetModelMemory() }
        guard ChatSettings.model != modelChoice, status != .responding else { return }
        modelChoice = ChatSettings.model
        lab.models.route(.chat, to: modelChoice.modelID)   // ← SDK
        refreshModelStatus()
        // The session is rebuilt on the next turn, carrying the conversation over to the new model.
        if status == .ready, session == nil { openSavedConversation() }
    }

    // MARK: conversation

    /// Reopens the saved conversation: always what the user saw; the model's memory of it only
    /// when "Remember conversations" is on.
    private func openSavedConversation() {
        let saved = store.load()
        let memory = ChatSettings.remember ? saved?.model : nil
        do {
            let session = try makeSession(restoring: memory)
            if let shown = saved?.shown { try session.hostTranscript.restore(from: shown) }   // ← SDK
            if memory == nil, let last = session.hostTranscript.entries.last?.turn { memoryBoundaryTurn = last }   // ← SDK
            install(session)
        } catch {
            errorMessage = "Couldn't open the saved conversation: \(error.localizedDescription)"
            if let fresh = try? makeSession(restoring: nil) { install(fresh) }
        }
    }

    func newConversation() {
        guard status != .responding else { return }
        Task { await pool.releaseAll() }   // ← SDK (MCPAppsHost)
        store.clear()
        memoryBoundaryTurn = nil
        session = nil
        sessionSignature = nil
        if status == .ready, let fresh = try? makeSession(restoring: nil) { install(fresh) }
    }

    func send(_ text: String) {
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        Task { await respond { $0.streamResponse(to: prompt) } }   // ← SDK
    }

    /// A widget's `ui/message` — only reached when Settings allows widget messages.
    func sendFromWidget(_ text: String, instance: String) {
        Task { await respond { $0.streamResponse(to: text, fromAppInstance: instance) } }   // ← SDK
    }

    /// Runs a streamed turn. The view draws the reply as it arrives from
    /// `hostTranscript.replyInProgress`, so the stream only needs draining here.
    private func respond(_ turn: (LocalLMLabSession) -> AsyncThrowingStream<String, any Error>) async {
        guard status == .ready else { return }
        let session: LocalLMLabSession
        do {
            session = try currentSession()
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        status = .responding
        defer {
            status = .ready
            save()
        }
        do {
            for try await _ in turn(session) {}
        } catch {
            errorMessage = await GenerationErrorDescription.describe(error)   // ← SDK
        }
    }

    /// The session for the next turn. A session follows `lab.mcp` by itself (tools turned on or
    /// off, servers added, trust changed: picked up on its next turn). What it can't follow is a
    /// different model or a change to the app's own tools; then a new session takes over the
    /// conversation: the model's memory (its transcript) and what the user sees (the archive).
    private func currentSession() throws -> LocalLMLabSession {
        if let session, sessionSignature == signature() { return session }
        guard let old = session else {
            let fresh = try makeSession(restoring: nil)
            install(fresh)
            return fresh
        }
        let fresh = try makeSession(restoring: old.languageModelSession.transcript)   // ← SDK
        try fresh.hostTranscript.restore(from: old.hostTranscript.archive())   // ← SDK
        // Live widgets call through the session they were made with: re-create them on the new one.
        Task { await pool.releaseAll() }   // ← SDK (MCPAppsHost)
        install(fresh)
        return fresh
    }

    private func makeSession(restoring memory: Transcript?) throws -> LocalLMLabSession {
        // A saved conversation carries its own instructions; a new one gets the app's.
        var session = try lab.makeSession(   // ← SDK
            route: .chat, tools: builtInTools, instructions: memory == nil ? Self.instructions : nil,
            restoring: memory, mcpAppHints: true, authorizer: authorizer)
        session.retryOnContextOverflow = RetryPolicy(maxRetries: 2, compact: Self.dropOldestHalf)   // ← SDK
        session.turnContext = { Self.clock(Date()) }   // ← SDK
        sessionSignature = signature()
        return session
    }

    /// The app's own tools, alongside the MCP servers'. The SDK's clock (`getCurrentTime`, rated
    /// read-only, so it never asks) lets the model check the date when it needs to — e.g. to turn
    /// "tomorrow" into a date for Todoist. It is in addition to the date sent with each turn.
    private var builtInTools: [any Tool] {
        ChatSettings.clockTool ? [ClockTool()] : []   // ← SDK
    }

    var builtInToolNames: [String] { builtInTools.map(\.name) }

    private func install(_ session: LocalLMLabSession) {
        self.session = session
    }

    /// What a session can't change by itself: the model and the app's own tools.
    private func signature() -> String {
        ([modelChoice.rawValue] + builtInToolNames).joined(separator: "\n")
    }

    /// The current date and time, sent with every turn: a model has no clock, so without it
    /// "what's due tomorrow?" resolves against a date from its training data.
    nonisolated static func clock(_ now: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: now)
        let weekday = calendar.weekdaySymbols[(parts.weekday ?? 1) - 1]
        let offset = timeZone.secondsFromGMT(for: now) / 60
        let date = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        let time = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        let utc = String(format: "UTC%@%02d:%02d", offset < 0 ? "-" : "+", abs(offset) / 60, abs(offset) % 60)
        return "[Current date and time: \(weekday) \(date) \(time), \(timeZone.identifier) (\(utc)). "
            + "Use it for relative dates such as today, tomorrow or next week.]"
    }

    /// Context overflow (e.g. a long conversation moved to the smaller on-device model): keep the
    /// instructions and the newer half of the conversation, starting at a user turn.
    nonisolated static func dropOldestHalf(_ transcript: Transcript) -> Transcript {
        let entries = Array(transcript)
        let prompts = entries.indices.filter { if case .prompt = entries[$0] { true } else { false } }
        guard prompts.count > 1 else { return transcript }
        let keepFrom = prompts[prompts.count / 2]
        var kept: [Transcript.Entry] = []
        if let first = entries.first, case .instructions = first { kept.append(first) }
        kept.append(contentsOf: entries[keepFrom...])
        return Transcript(entries: kept)
    }

    private func save() {
        guard let session else { return }
        store.save(shown: try? session.hostTranscript.archive(),   // ← SDK
                   model: ChatSettings.remember ? session.languageModelSession.transcript : nil)   // ← SDK
    }

    // MARK: servers (saved list; quiet reconnect)

    /// The SDK's snapshot (cached tools with the user's on/off choices, trust, approvals, drift),
    /// plus whether the server needed no credential when last connected.
    private struct SavedServer: Codable {
        var snapshot: MCPServerSnapshot   // ← SDK
        var noAuth: Bool
    }

    /// The list saved before snapshots (servers.v1), read once to migrate.
    private struct SavedServerV1: Codable {
        var url: URL
        var name: String
        var authType: MCPAuthType   // ← SDK
        var manualClientID: String?
        var noAuth: Bool
        var tools: [MCPToolDescriptor]?   // ← SDK
        var trust: MCPServerTrust?   // ← SDK
        var toolApproval: ToolApproval?   // ← SDK
    }

    private let savedServersKey = "servers.v2"
    private let savedServersV1Key = "servers.v1"

    private func loadSavedServers() -> [SavedServer] {
        if let data = UserDefaults.standard.data(forKey: savedServersKey),
           let saved = try? JSONDecoder().decode([SavedServer].self, from: data) {
            return saved
        }
        let v1 = (UserDefaults.standard.data(forKey: savedServersV1Key)
            .flatMap { try? JSONDecoder().decode([SavedServerV1].self, from: $0) }) ?? []
        return v1.map {
            SavedServer(snapshot: MCPServerSnapshot(id: MCPServerID(rawValue: $0.url.absoluteString), url: $0.url, displayName: $0.name,   // ← SDK
                                                    authType: $0.authType, manualClientID: $0.manualClientID, tools: $0.tools ?? [],
                                                    trust: $0.trust ?? .untrusted, toolApproval: $0.toolApproval),
                        noAuth: $0.noAuth)
        }
    }

    private func restoreServers() async {
        let saved = loadSavedServers()
        // Restored with trust and the list it trusted, so a server whose tools changed while the app
        // was closed shows "tools changed since trusted" once reconnected.
        manager.restore(from: saved.map(\.snapshot))   // ← SDK
        // Only servers that need no sign-in, or have a stored credential, reconnect at launch: this
        // app never opens a browser unprompted.
        for server in saved where server.noAuth || MCPCredentialProbe.storedKind(for: server.snapshot.url) != nil {   // ← SDK
            _ = await manager.reconnect(server.snapshot.id)   // ← SDK
        }
        servers.$servers.dropFirst().sink { [weak self] in self?.persist($0) }.store(in: &cancellables)   // ← Components
    }

    private func persist(_ states: [MCPServerID: MCPServerState]) {   // ← SDK
        let previous = loadSavedServers()
        let saved = manager.snapshot().map { snapshot in   // ← SDK
            SavedServer(snapshot: snapshot,
                        noAuth: states[snapshot.id]?.connectionStatus == .connected
                            ? MCPCredentialProbe.storedKind(for: snapshot.url) == nil   // ← SDK
                            : previous.first { $0.snapshot.id == snapshot.id }?.noAuth ?? false)
        }
        if let data = try? JSONEncoder().encode(saved) { UserDefaults.standard.set(data, forKey: savedServersKey) }
        UserDefaults.standard.removeObject(forKey: savedServersV1Key)
    }

    /// The MCP tools the model is given on its next turn.
    var modelTools: [MCPToolDescriptor] { manager.toolsForSession() }   // ← SDK

    /// Connected servers none of whose tools are on: the model can't use them yet. (New tools start
    /// off; the user turns on the ones they want in the server list.)
    var serversWithNoToolsOn: [MCPServerState] {   // ← SDK
        servers.sortedServers.filter { state in   // ← Components
            state.connectionStatus == .connected && !state.tools.isEmpty
                && !state.tools.contains { $0.enabled && $0.isModelVisible }   // ← SDK
        }
    }

    /// The server a tool call went to, for its widget.
    func serverID(of record: ToolCallRecord) -> MCPServerID? {   // ← SDK
        if case .mcp(let server, _) = record.tool { return server }   // ← SDK
        return nil
    }
}

struct ChatError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

/// The open conversation on disk (Application Support/MCPChat): what the user saw
/// (`HostTranscript.archive()`) and, when "Remember conversations" is on, the model's transcript.
struct ConversationStore {
    struct Saved {
        var shown: Data?
        var model: Transcript?
    }

    private let directory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MCPChat/Conversation", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }()

    private var shownFile: URL { directory.appendingPathComponent("shown.json") }
    private var modelFile: URL { directory.appendingPathComponent("model.json") }

    func load() -> Saved? {
        let shown = try? Data(contentsOf: shownFile)
        let model = (try? Data(contentsOf: modelFile)).flatMap { try? JSONDecoder().decode(Transcript.self, from: $0) }
        return shown == nil && model == nil ? nil : Saved(shown: shown, model: model)
    }

    func save(shown: Data?, model: Transcript?) {
        if let shown { try? shown.write(to: shownFile, options: .atomic) }
        if let model, let data = try? JSONEncoder().encode(model) {
            try? data.write(to: modelFile, options: .atomic)
        } else {
            forgetModelMemory()
        }
    }

    func forgetModelMemory() {
        try? FileManager.default.removeItem(at: modelFile)
    }

    func clear() {
        try? FileManager.default.removeItem(at: shownFile)
        forgetModelMemory()
    }
}
```

### `Sources/MCPChat/WidgetSlot.swift`

One tool call's view. First showing: fetch the server's view, cache it by hash, bind it to the
call. Later (scrolled back past the live limit, after a relaunch, after a session switch):
`MCPAppRecreation.revalidate` decides whether the stored result still fits the server's current
view. The view's own calls go through `MCPAppsSessionBackend` → the session's authorizer. A view
whose content changed since it was approved gets a new instance ID, so the authorizer asks again,
and each showing is recorded in the audit log.

```swift
import AppKit
import LocalLMLabSDKCore   // ← SDK
import LocalLMLabSDKMCPAppsHost   // ← SDK (MCPAppsHost)
import SwiftUI

// A tool call's MCP App widget, inline under the call in the conversation.
//
// - First showing: the widget is fetched from the server, cached by hash and bound to the call.
// - Live widgets are capped (`MCPAppViewPool`, Settings → Live widgets). A widget released past the
//   cap shows its snapshot until it scrolls back into view or is clicked, then it is re-created.
// - Re-creating (after the cap, after a relaunch, or after the session was rebuilt) checks the
//   server first (`MCPAppRecreation.revalidate`): the current widget gets the stored result when the
//   tool's output still has the same shape; otherwise the user is offered a refresh. Offline, the
//   cached version is shown view-only.
// - Calls a widget makes go through the session (`MCPAppsSessionBackend`), so the session's
//   authorizer asks the user exactly as it does for the model's calls, and they are recorded.

struct WidgetSlot: View {
    let record: ToolCallRecord   // ← SDK
    @ObservedObject var chat: ChatModel
    @ObservedObject var pool: MCPAppViewPool   // ← SDK (MCPAppsHost)

    enum Phase {
        case idle
        case loading
        case live(MCPAppViewController, viewOnly: Bool, changed: Bool)   // ← SDK (MCPAppsHost)
        case needsRefresh(automatic: Bool)
        case unavailable(String)
    }

    @State private var phase: Phase = .idle
    @State private var refreshing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            content
            footer
        }
        .onAppear { if !pool.isLive(record.id) { Task { await activate() } } }   // ← SDK (MCPAppsHost)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .live(let controller, _, _) where pool.isLive(record.id):   // ← SDK (MCPAppsHost)
            LiveWidget(controller: controller)
                .onTapGesture { pool.touch(record.id) }   // ← SDK (MCPAppsHost)
        case .live, .idle:
            if let snapshot = pool.snapshot(for: record.id) {   // ← SDK (MCPAppsHost)
                Image(nsImage: snapshot)
                    .resizable().aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: 420)
                    .opacity(0.6)
                    .overlay { Label("Click to reactivate", systemImage: "play.circle").padding(8).background(.regularMaterial, in: Capsule()) }
                    .onTapGesture { Task { await activate() } }
            } else {
                placeholder("Interactive view", systemImage: "rectangle.on.rectangle") {
                    Button("Show") { Task { await activate() } }
                }
            }
        case .loading:
            placeholder("Loading view…", systemImage: nil) { ProgressView().controlSize(.small) }
        case .needsRefresh(let automatic):
            placeholder("This view changed since this answer. The saved result may not fit it.",
                        systemImage: "arrow.triangle.2.circlepath") {
                Button(automatic ? "Refresh" : "Re-run tool…") { Task { await refresh() } }
                    .disabled(refreshing)
            }
        case .unavailable(let reason):
            placeholder(reason, systemImage: "wifi.slash") {
                Button("Retry") { Task { await activate() } }
            }
        }
    }

    @ViewBuilder private var footer: some View {
        let background = chat.session?.hostTranscript.appOnlyCallCount(for: record.id) ?? 0   // ← SDK
        HStack(spacing: 10) {
            if case .live(_, let viewOnly, let changed) = phase {
                if viewOnly { Label("Offline — view only", systemImage: "wifi.slash") }
                if changed { Label("Updated view", systemImage: "sparkles") }
            }
            if background > 0 { Label("\(background) background update\(background == 1 ? "" : "s")", systemImage: "arrow.clockwise") }
        }
        .font(.caption2).foregroundStyle(.secondary)
    }

    private func placeholder(_ text: String, systemImage: String?, @ViewBuilder action: () -> some View) -> some View {
        HStack(spacing: 10) {
            if let systemImage { Image(systemName: systemImage).foregroundStyle(.secondary) }
            Text(text).foregroundStyle(.secondary)
            Spacer()
            action()
        }
        .font(.callout)
        .padding(12)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: lifecycle

    private func activate() async {
        if case .loading = phase { return }
        guard let session = chat.session, let server = chat.serverID(of: record), let uri = record.app?.resourceURI,   // ← SDK
              record.mcpResult != nil else { return }   // ← SDK
        phase = .loading
        let resource: MCPAppResource   // ← SDK (MCPAppsHost)
        var viewOnly = false
        var changed = false
        if chat.widgetCache.sha256(forRecord: record.id) == nil {   // ← SDK (MCPAppsHost)
            // First showing of this call: the server's current widget, kept and bound to the call.
            do {
                resource = try await chat.widgetCache.fetch(resourceURI: uri, server: server, manager: chat.manager, recordID: record.id)   // ← SDK (MCPAppsHost)
            } catch {
                phase = .unavailable("Couldn't load the view (\(error.localizedDescription)).")
                return
            }
        } else {
            let check = await MCPAppRecreation.revalidate(   // ← SDK (MCPAppsHost)
                record, source: MCPServerManagerWidgetSource(manager: chat.manager, server: server), cache: chat.widgetCache)   // ← SDK (MCPAppsHost)
            switch check?.decision {
            case .render(let offline)?:
                guard let current = check?.resource else { phase = .unavailable("The view is no longer available."); return }
                resource = current
                viewOnly = offline
                changed = check?.widgetChanged ?? false
            case .needsRefresh(let automatic)?:
                phase = .needsRefresh(automatic: automatic)
                return
            case .notApproved?:
                phase = .unavailable("This version of the view isn't approved.")
                return
            case .unavailable?, nil:
                phase = .unavailable("The server can't be reached and this view isn't saved.")
                return
            }
        }

        // A changed widget is a new instance, so the authorizer asks it again (security review 2026-10-28, C26).
        let instance = MCPAppWidgetSlot.instanceID(record: record.id, widget: resource.sha256, bound: chat.widgetCache.sha256(forRecord: record.id))   // ← SDK (MCPAppsHost)
        chat.manager.audit.record(.widgetShown(instance: instance, server: server, sha256: resource.sha256,   // ← SDK
                                               changedSinceApproved: instance != record.id))
        let controller = pool.controller(for: instance) {   // ← SDK (MCPAppsHost)
            var actions = MCPAppsHostActions.session(session, instance: instance, openLink: { NSWorkspace.shared.open($0) })   // ← SDK (MCPAppsHost)
            // Route widget messages through the chat so the turn shows as running and is saved.
            actions.sendMessage = { [weak chat] text in chat?.sendFromWidget(text, instance: instance) }
            return MCPAppViewController(   // ← SDK (MCPAppsHost)
                resource: resource,
                tools: chat.manager.servers[server]?.tools ?? record.toolDescriptor.map { [$0] } ?? [],   // ← SDK
                backend: viewOnly ? OfflineBackend() as any MCPAppsBackend   // ← SDK (MCPAppsHost)
                    : MCPAppsSessionBackend(session: session, manager: chat.manager, server: server, instance: instance),   // ← SDK (MCPAppsHost)
                configuration: MCPAppsBridgeConfiguration(   // ← SDK (MCPAppsHost)
                    hostName: "MCP Chat", hostVersion: "0.1",
                    hostContext: ["displayMode": .string("inline"), "locale": .string(Locale.current.identifier(.bcp47))]),
                bridgePolicy: ChatWidgetPolicy(viewOnly: viewOnly),
                sandboxPolicy: .closed,
                actions: actions)
        }
        MCPAppRecreation.deliver(record, to: controller)   // ← SDK (MCPAppsHost)
        phase = .live(controller, viewOnly: viewOnly, changed: changed)
        await controller.load()   // ← SDK (MCPAppsHost)
    }

    /// Re-runs the call (as the host, through the session's authorizer). The fresh result arrives
    /// as a new call at the end of the conversation, with the current view.
    private func refresh() async {
        guard let session = chat.session, let server = chat.serverID(of: record), case .mcp(_, let tool) = record.tool else { return }   // ← SDK
        refreshing = true
        defer { refreshing = false }
        let arguments = MCPAppRecreation.toolInput(from: record.arguments)   // ← SDK (MCPAppsHost)
        if case .failure(let error) = await session.callMCPTool(server: server, tool: tool, arguments: arguments, initiator: .host) {   // ← SDK
            chat.errorMessage = "Refresh failed: \(error)"
        }
    }
}

/// Observes the controller so the slot follows the widget's reported height.
private struct LiveWidget: View {
    @ObservedObject var controller: MCPAppViewController   // ← SDK (MCPAppsHost)

    var body: some View {
        MCPAppView(controller: controller)   // ← SDK (MCPAppsHost)
            .frame(height: max(80, controller.contentHeight ?? 360))   // ← SDK (MCPAppsHost)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.quaternary))
    }
}

/// What a widget may ask the host for, on top of the protocol's own rules. Tool calls are allowed
/// here because the session's authorizer asks the user; messages and model context follow Settings.
struct ChatWidgetPolicy: MCPAppsBridgePolicy {   // ← SDK (MCPAppsHost)
    let viewOnly: Bool

    func authorizeToolCall(name: String, arguments: [String: MCPValue]) async -> MCPAppsDecision {   // ← SDK (MCPAppsHost)
        viewOnly ? .deny("Offline: this view is view-only") : .allow
    }

    func authorizeOpenLink(_ url: URL) async -> MCPAppsDecision {   // ← SDK (MCPAppsHost)
        url.scheme?.lowercased() == "https" ? .allow : .deny("Only https links may be opened")
    }

    func authorizeMessage(text: String) async -> MCPAppsDecision {   // ← SDK (MCPAppsHost)
        ChatSettings.allowWidgetMessages ? .allow : .deny("Widget messages are off in Settings")
    }

    func authorizeModelContextUpdate() async -> MCPAppsDecision {   // ← SDK (MCPAppsHost)
        ChatSettings.allowWidgetContext ? .allow : .deny("Widget context is off in Settings")
    }
}

/// The backend for a view-only (offline) widget: nothing reaches the server.
struct OfflineBackend: MCPAppsBackend {   // ← SDK (MCPAppsHost)
    func callTool(name: String, arguments: [String: MCPValue]) async -> Result<MCPToolResult, MCPServerError> { .failure(.notConnected) }   // ← SDK
    func readResource(uri: String) async -> Result<MCPResourceContent, MCPServerError> { .failure(.notConnected) }   // ← SDK
}
```

### `Sources/MCPChat/ChatViews.swift` (excerpt)

The conversation is a `ForEach` over `hostTranscript.entries` plus `replyInProgress`; the server
list and the approval sheet are `Components`.

```swift
import LocalLMLabSDKComponents   // ← Components
import LocalLMLabSDKCore   // ← SDK
import LocalLMLabSDKMCPAppsHost   // ← SDK (MCPAppsHost)
import SwiftUI

struct ChatRootView: View {
    @ObservedObject var chat: ChatModel

    var body: some View {
        VStack(spacing: 0) {
            if let session = chat.session {
                ConversationView(chat: chat, transcript: session.hostTranscript)   // ← SDK
            } else {
                ModelSetupView(chat: chat)
            }
            ForEach(chat.serversWithNoToolsOn, id: \.id) { server in
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle").foregroundStyle(.orange)
                    Text("\(server.displayName) is connected, but none of its tools are on, so the model can't use it.")
                    Spacer()
                    Button("Choose Tools…") { chat.showServers = true }
                }
                .font(.callout)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(.orange.opacity(0.1))
            }
            Divider()
            Composer(chat: chat)
        }
        .frame(minWidth: 640, minHeight: 560)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Text(chat.modelChoice.title).font(.callout).foregroundStyle(.secondary)
            }
            ToolbarItemGroup {
                ToolsBadge(chat: chat)
                Button { chat.showServers = true } label: { Label("MCP Servers", systemImage: "server.rack") }
                Button { chat.newConversation() } label: { Label("New Chat", systemImage: "square.and.pencil") }
                    .disabled(chat.status == .responding)
            }
        }
        .sheet(isPresented: $chat.showServers) {
            VStack(alignment: .trailing) {
                MCPServerPickerView(manager: chat.servers)   // ← Components
                Button("Done") { chat.showServers = false }.keyboardShortcut(.defaultAction)
            }
            .padding()
            .frame(minWidth: 560, minHeight: 480)
        }
        .toolConfirmationSheet(chat.toolConfirm)   // ← Components
        .alert("Something went wrong", isPresented: Binding(get: { chat.errorMessage != nil }, set: { if !$0 { chat.errorMessage = nil } })) {
            Button("OK") { chat.errorMessage = nil }
        } message: {
            Text(chat.errorMessage ?? "")
        }
        .task { await chat.start() }
    }
}

// … ModelSetupView — the first-run "download the model" screen (plain SwiftUI, omitted)

private struct ConversationView: View {
    @ObservedObject var chat: ChatModel
    let transcript: HostTranscript   // ← SDK
    @State private var position = ScrollPosition(edge: .bottom)

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if transcript.entries.isEmpty {   // ← SDK
                    Text("Ask something. Try “What's due today?” with Todoist connected.")
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 60)
                }
                ForEach(transcript.entries) { entry in   // ← SDK
                    EntryView(entry: entry, chat: chat)
                        .id(entry.id)
                    if let boundary = chat.memoryBoundaryTurn, entry.id == lastID(ofTurn: boundary) {
                        MemoryDivider()
                    }
                }
                if let reply = transcript.replyInProgress {   // ← SDK
                    ReplyInProgressView(reply: reply)
                } else if chat.status == .responding {
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Thinking…").foregroundStyle(.secondary) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            // Room below the newest item, so it never sits against the message box.
            .padding(.bottom, 72)
        }
        .scrollPosition($position)
        .defaultScrollAnchor(.bottom)
        // Follow the conversation while the user is at the bottom: whatever makes it taller — a new
        // message, the spinner, streaming text, a widget loading or resizing — scrolls it into view.
        // Someone who scrolled up to read stays where they are.
        .onScrollGeometryChange(for: Layout.self) { geometry in
            Layout(contentHeight: geometry.contentSize.height,
                   distanceFromBottom: geometry.contentSize.height - geometry.contentOffset.y - geometry.containerSize.height)
        } action: { old, new in
            if new.contentHeight != old.contentHeight, old.distanceFromBottom < 120 {
                position.scrollTo(edge: .bottom)
            }
        }
        // Sending a message always brings the bottom into view.
        .onChange(of: chat.status) { _, status in
            if status == .responding { withAnimation { position.scrollTo(edge: .bottom) } }
        }
    }

    private struct Layout: Equatable {
        var contentHeight: CGFloat
        var distanceFromBottom: CGFloat
    }

    private func lastID(ofTurn turn: Int) -> String? {
        transcript.entries.last { $0.turn == turn }?.id   // ← SDK
    }
}

// … MemoryDivider — "the model doesn't remember the messages above" (plain SwiftUI, omitted)

private struct EntryView: View {
    let entry: HostTranscript.Entry   // ← SDK
    @ObservedObject var chat: ChatModel

    var body: some View {
        switch entry.content {   // ← SDK
        case .user(let text):
            UserBubble(text: text, fromWidget: entry.appInstance != nil)   // ← SDK
        case .assistant(let text):
            AssistantMessage(text: text)
        case .reasoning(let text):
            ReasoningDisclosure(text: text)
        case .toolCall(let record):   // ← SDK
            ToolCallView(record: record, chat: chat)
        case .appContext(_, let text):   // ← SDK
            DisclosureGroup {
                Text(text).font(.caption.monospaced()).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                Label("A view shared context with the model", systemImage: "rectangle.and.text.magnifyingglass")
                    .font(.caption).foregroundStyle(.secondary)
            }
        @unknown default:
            EmptyView()
        }
    }
}

// … UserBubble — a right-aligned bubble ("Sent by a view" when appInstance is set) (plain SwiftUI, omitted)

// … AssistantMessage — the answer as Markdown (plain SwiftUI, omitted)

private struct ReplyInProgressView: View {
    let reply: HostTranscript.ReplyInProgress   // ← SDK

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let reasoning = reply.reasoning { ReasoningDisclosure(text: reasoning, thinking: reply.isReasoning) }   // ← SDK
            if reply.text.isEmpty {   // ← SDK
                if reply.reasoning == nil {   // ← SDK
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Thinking…").foregroundStyle(.secondary) }
                }
            } else {
                AssistantMessage(text: reply.text)   // ← SDK
            }
        }
    }
}

/// The model's reasoning, collapsed by default.
// … ReasoningDisclosure — a collapsed "Reasoning" / "Thinking…" section (plain SwiftUI, omitted)

private struct ToolCallView: View {
    let record: ToolCallRecord   // ← SDK
    @ObservedObject var chat: ChatModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Arguments").font(.caption2).foregroundStyle(.secondary)
                    Text(record.argumentsDescription).font(.caption.monospaced()).textSelection(.enabled)   // ← SDK
                    if let output = record.output {   // ← SDK
                        Text("Result").font(.caption2).foregroundStyle(.secondary)
                        Text(output.prefix(2000)).font(.caption.monospaced()).textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                HStack(spacing: 6) {
                    stateIcon
                    Text(record.tool.name).font(.callout.monospaced())   // ← SDK
                    if let by = initiatorLabel { Text(by).font(.caption2).foregroundStyle(.secondary) }
                    if case .denied(let reason) = record.state { Text("Not allowed: \(reason)").font(.caption).foregroundStyle(.secondary) }   // ← SDK
                    if case .failed(let reason) = record.state { Text(reason).font(.caption).foregroundStyle(.red).lineLimit(1) }   // ← SDK
                }
            }
            if record.app != nil, record.state == .finished, record.mcpResult.map({ !$0.isError }) ?? false {   // ← SDK
                WidgetSlot(record: record, chat: chat, pool: chat.pool)   // ← SDK (MCPAppsHost)
            }
        }
    }

    private var initiatorLabel: String? {
        switch record.initiator {   // ← SDK
        case .model: nil
        case .app: "by a view"
        case .host: "refresh"
        @unknown default: nil
        }
    }

    @ViewBuilder private var stateIcon: some View {
        switch record.state {   // ← SDK
        case .awaitingApproval: Image(systemName: "hand.raised").foregroundStyle(.orange)
        case .running: ProgressView().controlSize(.mini)
        case .finished: Image(systemName: "checkmark.circle").foregroundStyle(.green)
        case .failed: Image(systemName: "exclamationmark.triangle").foregroundStyle(.red)
        case .denied: Image(systemName: "nosign").foregroundStyle(.secondary)
        @unknown default: Image(systemName: "questionmark.circle")
        }
    }
}

// … Composer — the message field (plain SwiftUI, omitted)

// … SettingsView — @AppStorage toggles for the ChatSettings keys (plain SwiftUI, omitted)

private struct ToolsBadge: View {
    @ObservedObject var chat: ChatModel
    @ObservedObject private var servers: MCPServerManagerObservable   // ← Components
    @State private var showList = false

    init(chat: ChatModel) {
        self.chat = chat
        self.servers = chat.servers
    }

    var body: some View {
        let tools = chat.modelTools   // ← SDK
        let builtIn = chat.builtInToolNames
        let count = tools.count + builtIn.count
        Button { showList.toggle() } label: {
            Label("\(count) tool\(count == 1 ? "" : "s")", systemImage: "wrench.and.screwdriver")
                .labelStyle(.titleAndIcon)
        }
        .help("MCP tools the model can use")
        .popover(isPresented: $showList) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Tools the model can use").font(.headline)
                ForEach(builtIn, id: \.self) { name in
                    HStack(spacing: 6) {
                        Text(name).font(.callout.monospaced())
                        Text("built in").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                if tools.isEmpty {
                    Text("No MCP tools. Turn tools on in the server list.").foregroundStyle(.secondary)
                }
                ForEach(tools, id: \.name) { tool in
                    HStack(spacing: 6) {
                        Text(tool.name).font(.callout.monospaced())
                        if tool.app != nil { Image(systemName: "rectangle.on.rectangle").help("Shows an interactive view") }   // ← SDK
                    }
                }
                Button("Server List…") { showList = false; chat.showServers = true }.padding(.top, 4)
            }
            .padding(14).frame(minWidth: 260, alignment: .leading)
        }
    }
}
```

### `Sources/MCPChat/MCPChatApp.swift`

```swift
import AppKit
import LocalLMLabSDKCore   // ← SDK
import SwiftUI

// OAuth callbacks arrive as a custom-scheme URL. Route them through the AppDelegate, not SwiftUI's
// .onOpenURL — WindowGroup opens an extra window per open-URL event.
private final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls { MCPOAuthRedirectListener.shared.handleRedirect(url) }   // ← SDK
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct MCPChatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var chat: ChatModel

    init() {
        // Distinct scheme (see Info.plist) so this app's OAuth callback can't reach another app.
        MCPOAuthFlow.redirectURI = "mcpchat://oauth/callback"   // ← SDK
        _chat = StateObject(wrappedValue: ChatModel())
    }

    var body: some Scene {
        WindowGroup {
            ChatRootView(chat: chat)
        }
        .handlesExternalEvents(matching: [])
        .defaultSize(width: 820, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Chat") { chat.newConversation() }.keyboardShortcut("n")
            }
        }

        Settings {
            SettingsView()
        }
    }
}
```

**Tally**: 140 lines carry a marker — more than any other example, because this one is mostly SDK
surface: 86 `← SDK` (setup, sessions, the transcript the UI draws, saving and restoring servers
and conversations), 40 `← SDK (MCPAppsHost)` (rendering, the pool, the cache, re-creation, the
bridge policy), 4 `← SDK (Inference)` (the pinned Qwen3 provider and its download), 10
`← Components` (the server list, the approval sheet, the observable server state). What the app writes itself is the chat look,
the settings, where conversations and servers are saved, and the policy a view runs under
(`ChatWidgetPolicy`: tool calls allowed because the session's authorizer asks; messages and
shared context per Settings; https links only).

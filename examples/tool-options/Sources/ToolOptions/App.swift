import Foundation
import LocalLMLabSDKCore
import LocalLMLabSDKInference
import SwiftUI

// A small chat with the example's plug-ins (Options.swift), on Apple's on-device model, or a local open model with
// `--model mlx:<Hugging Face repo>` (e.g. mlx-community/Qwen3.8-27B-4bit). What it shows:
// - plug-ins from the open tools package, with options added and one of ours removed;
// - access asked through SystemPermissions, the SDK's one place for it;
// - every change approved by the user first (a ToolCallAuthorizer), with the SDK's own words for what it changes.

@main
struct ToolOptionsApp: App {
    init() {
        // `--ask "message"`: one message from the terminal, the reply printed, then quit. Changes are declined unless
        // `--allow-changes` is given too. Run it through the app bundle (`open -W … --args --ask …`) so it has the
        // app's Calendar, Reminders and Contacts access.
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--ask"), index + 1 < arguments.count {
            let message = arguments[index + 1], allow = arguments.contains("--allow-changes")
            Task { @MainActor in
                let chat = Chat(confirm: { call in
                    print("CONFIRM \(call.toolName) \(call.impactReason ?? "") → \(allow ? "allowed" : "declined")")
                    return allow
                })
                await chat.send(message)
                for line in chat.lines { print("\(line.kind): \(line.text)") }
                fflush(stdout)
                exit(0)
            }
        }
    }

    var body: some Scene {
        WindowGroup("Tool Options") { ChatView() }
    }
}

/// One line of the chat: the user, the assistant, or a tool call.
struct Line: Identifiable {
    enum Kind { case user, assistant, tool, note }
    let id = UUID()
    let kind: Kind
    let text: String
}

/// Access a turn found missing (`ToolGate.needsPermission`): asked for after the turn, then the message sent again.
struct AccessRequest: Identifiable {
    let id = UUID()
    let displayName: String
    let missing: [PluginPermission]
    let message: String
}

/// A change waiting for the user's yes or no.
struct Approval: Identifiable {
    let id = UUID()
    let call: PendingToolCall
    let answer: CheckedContinuation<Bool, Never>
}

@MainActor
final class Chat: ObservableObject {
    @Published var lines: [Line] = []
    @Published var busy = false
    @Published var approval: Approval?
    @Published var access: AccessRequest?
    let lab = LocalLMLab(configuration: .init(providers: [SystemModelProvider(), MLXModelProvider()]))
    private var session: LocalLMLabSession?
    /// How a change is approved: the sheet, or the terminal mode's answer.
    private let confirmOverride: (@Sendable (PendingToolCall) async -> Bool)?

    init(confirm: (@Sendable (PendingToolCall) async -> Bool)? = nil) {
        confirmOverride = confirm
        let arguments = CommandLine.arguments
        let model = arguments.firstIndex(of: "--model").flatMap { $0 + 1 < arguments.count ? ModelID(arguments[$0 + 1]) : nil }
        lab.models.route("chat", to: model ?? .system)
        for plugin in examplePlugins() { lab.tools.add(plugin, enabled: true) }
    }

    /// Reads run without asking; anything that changes data waits for the user.
    struct Authorizer: ToolCallAuthorizer {
        let ask: @Sendable (PendingToolCall) async -> Bool
        func authorize(_ call: PendingToolCall) async -> ToolCallDecision {
            if call.impact == .read { return .allow }
            return await ask(call) ? .allow : .deny(reason: "not approved")
        }
    }

    private func makeSession() throws -> LocalLMLabSession {
        if let session { return session }
        let today = Date().formatted(.dateTime.weekday(.wide).year().month(.wide).day())
        let made = try lab.makeSession(
            route: "chat",
            instructions: "You are a helpful assistant on the user's Mac. Today is \(today). Use the tools for the user's calendar, reminders and contacts.",
            includeMCPTools: false, includePlugins: true,
            // The SDK's picker with Apple's matcher, as ChatAgain uses: a few plug-ins per message, chosen for it, and
            // their option groups by the message's words.
            dynamicTools: DynamicTools.matching(SystemToolMatcher(), options: ToolMatchingOptions(maxTools: 6, additionThreshold: nil)),
            options: SessionOptions(effort: .off),   // a local thinking model answers without its thinking
            authorizer: Authorizer { [weak self] call in await self?.confirm(call) ?? false })
        session = made
        Task { [weak self] in
            for await event in made.events {
                if case .toolCallStarted(_, let name, let arguments) = event {
                    self?.lines.append(Line(kind: .tool, text: "\(name) \(arguments)"))
                }
            }
        }
        return made
    }

    private func confirm(_ call: PendingToolCall) async -> Bool {
        if let confirmOverride { return await confirmOverride(call) }
        return await withCheckedContinuation { continuation in approval = Approval(call: call, answer: continuation) }
    }

    func answer(_ yes: Bool) {
        approval?.answer.resume(returning: yes)
        approval = nil
    }

    func send(_ text: String) async {
        lines.append(Line(kind: .user, text: text))
        busy = true
        defer { busy = false }
        do {
            let session = try makeSession()
            let reply = try await session.respond(to: text)
            lines.append(Line(kind: .assistant, text: reply))
        } catch {
            lines.append(Line(kind: .note, text: "\(error)"))
        }
        // A tool whose plug-in lacks access told the model "you'll be asked after this reply": ask now, after a reply that
        // failed too.
        for gate in session?.gatesAfterTurn ?? [] {
            if case .needsPermission(_, let name, let missing) = gate {
                access = AccessRequest(displayName: name, missing: missing.sorted { $0.rawValue < $1.rawValue }, message: text)
                lines.append(Line(kind: .note, text: "\(name) needs access to \(missing.map(\.userData).sorted().joined(separator: " and "))."))
            }
        }
    }

    /// Asks macOS for the access a turn needed, through the SDK, and sends the message again: with the access, or
    /// without it when the user said no. Don't Allow is the answer: the app says where to change it and doesn't ask
    /// again or open System Settings by itself (App Review 5.1.1(iv)).
    func askMacOS(_ request: AccessRequest) async {
        access = nil
        var refused: [PluginPermission] = []
        for permission in request.missing {
            guard let connector = Connector(rawValue: permission.rawValue) else { continue }
            if await !SystemPermissions.requestAccess(connector).granted { refused.append(permission) }
        }
        if !refused.isEmpty {
            let what = refused.map(\.userData).joined(separator: " and ")
            lines.append(Line(kind: .note, text: "Going on without \(what). To change that: System Settings › Privacy & Security."))
            session?.skipForNextTurn(permissions: Set(refused))
        }
        await send(request.message)
    }
}

struct ChatView: View {
    @StateObject private var chat = Chat()
    @State private var draft = ""

    var body: some View {
        VStack(spacing: 0) {
            AccessBar()
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(chat.lines) { line in
                        Text(line.text)
                            .font(line.kind == .tool ? .caption.monospaced() : .body)
                            .foregroundStyle(line.kind == .tool || line.kind == .note ? .secondary : .primary)
                            .frame(maxWidth: .infinity, alignment: line.kind == .user ? .trailing : .leading)
                            .textSelection(.enabled)
                    }
                    if chat.lines.isEmpty {
                        Text("Try: \"Add a video call with Chris on Thursday at 11, the link is https://meet.example.com/abc\", "
                             + "\"Remind me to file the PX-12 report on Friday\", \"Add my colleague Sam Lee, 415-555-0199\", "
                             + "or \"When am I free tomorrow for an hour?\"")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
            }
            Divider()
            HStack {
                TextField("Message", text: $draft).onSubmit(send)
                Button("Send", action: send).disabled(draft.isEmpty || chat.busy)
            }
            .padding()
        }
        .frame(minWidth: 520, minHeight: 480)
        .sheet(item: $chat.access) { request in
            VStack(alignment: .leading, spacing: 12) {
                // One way on, to macOS's own request, where the user decides: a screen before it may not say "Allow" or
                // offer to put it off (App Review 5.1.1(iv)).
                Text("\(request.displayName) needs access").font(.headline)
                Text("Your last message needs \(request.missing.map(\.userData).joined(separator: " and ")). "
                     + "When macOS asks, you choose there whether to allow it. Then the message is sent again.")
                HStack {
                    Spacer()
                    Button("Continue") { Task { await chat.askMacOS(request) } }.keyboardShortcut(.defaultAction)
                }
            }
            .interactiveDismissDisabled()
            .padding()
            .frame(width: 420)
        }
        .sheet(item: $chat.approval) { approval in
            VStack(alignment: .leading, spacing: 12) {
                Text("Allow \(approval.call.toolName)?").font(.headline)
                // The SDK's own words for what the call changes ("changes Lee Park (card 2 of 2): …"), when it has them.
                if let reason = approval.call.impactReason { Text(reason) }
                Text(approval.call.argumentsDescription).font(.caption.monospaced()).foregroundStyle(.secondary)
                HStack {
                    Spacer()
                    Button("Don't Allow") { chat.answer(false) }
                    Button("Allow") { chat.answer(true) }.keyboardShortcut(.defaultAction)
                }
            }
            .padding()
            .frame(width: 420)
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        Task { await chat.send(text) }
    }
}

/// Access to Calendar, Reminders and Contacts, asked through SystemPermissions.
struct AccessBar: View {
    @State private var refresh = 0
    /// Refused in macOS's request, now or earlier: the button then opens System Settings instead of asking.
    @State private var refused: Set<Connector> = []

    var body: some View {
        HStack {
            ForEach([Connector.calendar, .reminders, .contacts], id: \.self) { connector in
                let granted = SystemPermissions.isAuthorized(connector), name = connector.rawValue.capitalized
                Button(granted ? "\(name) ✓" : refused.contains(connector) ? "\(name) in System Settings…" : "Connect \(name)…") {
                    if refused.contains(connector) { SystemPermissions.openSystemSettings(for: connector); return }
                    Task {
                        if await !SystemPermissions.requestAccess(connector).granted { refused.insert(connector) }
                        refresh += 1
                    }
                }
                .disabled(granted)
            }
            Spacer()
        }
        .padding(8)
        .id(refresh)
    }
}

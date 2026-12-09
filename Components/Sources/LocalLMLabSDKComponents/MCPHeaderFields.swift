import LocalLMLabSDKCore
import SwiftUI

/// One custom HTTP header being edited (`MCPHeaderFields`). `saved`: the server already has a value for it in
/// the Keychain, and an empty `value` keeps that value.
public struct MCPHeaderDraft: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public var name: String
    public var value: String
    public var saved: Bool

    public init(name: String = "", value: String = "", saved: Bool = false) {
        self.name = name
        self.value = value
        self.saved = saved
    }

    /// Drafts for a server's saved headers (`MCPServerState.customHeaderNames`): names shown, values not.
    public static func saved(_ names: [String]) -> [MCPHeaderDraft] { names.map { MCPHeaderDraft(name: $0, saved: true) } }

    /// For `MCPServerManager.addServer(headers:)`: rows with no name dropped, a saved row left blank kept as it is (nil).
    public static func change(_ drafts: [MCPHeaderDraft]) -> [String: String?] {
        var out: [String: String?] = [:]
        for draft in drafts {
            let name = draft.name.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            out[name] = draft.saved && draft.value.isEmpty ? .some(nil) : .some(draft.value)
        }
        return out
    }

    /// New values only (a server being added has none saved), for `ChatController.addSource(headers:)`.
    public static func values(_ drafts: [MCPHeaderDraft]) -> [String: String] {
        change(drafts).compactMapValues { $0 }
    }

    /// The first rule a set of drafts breaks (`MCPCustomHeaders.refusal`), in words; nil when they're fine.
    /// A saved row left blank stands in with a placeholder value, so only its name is checked.
    public static func problem(_ drafts: [MCPHeaderDraft], authType: MCPAuthType) -> String? {
        let named = drafts.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        if named.contains(where: { !$0.saved && $0.value.isEmpty }) { return nil }   // still being typed
        var check: [String: String] = [:]
        for draft in named {
            let name = draft.name.trimmingCharacters(in: .whitespaces)
            if check[name] != nil { return "The header \u{201C}\(name)\u{201D} is set twice." }
            check[name] = draft.saved && draft.value.isEmpty ? "saved" : draft.value
        }
        return MCPCustomHeaders.refusal(for: check, authType: authType)
    }
}

/// Header name and value pairs for a server at a web address: an API key that a service wants in a header of its own
/// (`x-api-key`, say). Values are typed into secure fields and go to the Keychain; a saved value is never shown.
public struct MCPHeaderFields: View {
    @Binding var drafts: [MCPHeaderDraft]
    let authType: MCPAuthType

    public init(drafts: Binding<[MCPHeaderDraft]>, authType: MCPAuthType = .none) {
        _drafts = drafts
        self.authType = authType
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach($drafts) { $draft in
                HStack(spacing: 6) {
                    TextField("Header name", text: $draft.name, prompt: Text("x-api-key"))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(width: 160)
                        .disabled(draft.saved)
                        .accessibilityLabel("Header name")
                    SecureField("Value", text: $draft.value, prompt: Text(draft.saved ? "Saved — leave empty to keep" : "Value"))
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Value of \(draft.name.isEmpty ? "the header" : draft.name)")
                    Button {
                        drafts.removeAll { $0.id == draft.id }
                    } label: { Image(systemName: "minus.circle") }
                        .buttonStyle(.borderless)
                        .help("Remove this header")
                        .accessibilityLabel("Remove header")
                }
            }
            Button {
                drafts.append(MCPHeaderDraft())
            } label: { Label("Add Header", systemImage: "plus") }
                .buttonStyle(.borderless)
                .disabled(drafts.count >= MCPCustomHeaders.maxCount)
            if let problem = MCPHeaderDraft.problem(drafts, authType: authType) {
                Text(problem).font(.system(size: 11)).foregroundStyle(.red)
            } else if !drafts.isEmpty {
                Text("Sent with every request to this server. Values are kept in your Keychain, never shown or logged.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
    }
}

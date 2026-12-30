import Foundation
import LocalLMLabSDKCore
import LocalLMLabSDKInference
import LocalLMLabSDKComponents

extension RouteName { static let chat: RouteName = "chat" }

/// Everything the window needs: the model, the saved chats, and the
/// chat that's open.
@MainActor @Observable
final class Chats {
    /// The model that answers: about 8 GB to download, for a Mac with
    /// 24 GB of memory or more.
    static let repo = "prism-ml/Ternary-Bonsai-2.5-27B-mlx-2bit"

    // Keeps what the model has read of each chat, on disk too (encrypted),
    // so a long chat is still quick after a relaunch.
    let mlx = MLXModelProvider(promptCache: .tiered())
    let lab: LocalLMLab
    let store: ConversationStore
    let folders = SavedWorkspaces(key: "folders")
    let confirmations = ToolConfirmationPresenter()

    private(set) var chat: ChatController?
    private(set) var needsDownload = false
    private(set) var progress: Double?
    var problem: String?

    static let defaultFolder = URL.applicationSupportDirectory
        .appending(path: "ChatDKChat/Chats")

    init(folder: URL = Chats.defaultFolder) {
        lab = LocalLMLab(configuration: .init(providers: [mlx]))
        store = ConversationStore(directory: folder)

        let model = ModelID(scheme: "mlx", rest: Self.repo)!
        lab.models.route(.chat, to: model)
        let state = lab.models.availability(for: model)
        needsDownload = state == .notDownloaded
    }

    // MARK: The model

    func download() async {
        progress = 0
        defer { progress = nil }
        do {
            for try await event in mlx.download(Self.repo) {
                if case .progress(_, _, let fraction) = event {
                    progress = fraction
                }
            }
            needsDownload = false
        } catch {
            problem = error.localizedDescription
        }
    }

    // MARK: The chats

    var isReplying: Bool { chat?.status == .responding }

    func newChat() { open(store.create().id) }

    func open(_ id: UUID) {
        guard !isReplying, id != chat?.conversation else { return }
        addTools(for: id)
        chat = ChatController(lab: lab, store: store, conversation: id,
                              configuration: configuration())
    }

    func delete(_ id: UUID) {
        if id == chat?.conversation {
            guard !isReplying else { return }
            chat = nil
        }
        store.delete(id)
    }

    // MARK: How each chat behaves

    private func configuration() -> ChatConfiguration {
        var configuration = ChatConfiguration.standard(
            lab: lab,
            setup: { [confirmations] in Self.setup(confirmations) },
            dynamicTools: { Self.toolPicker },
            reportError: { [weak self] in self?.problem = $0 })

        // Summarize a long chat at this model's tested size, or sooner if
        // this Mac's memory needs it. Then let the model search what came
        // before the summary.
        configuration.compactionPolicy = CompactionPolicy(
            memoryLimit: { [mlx] in mlx.promptCapacity(for: $0)?.maxTokens })
        configuration.memory = ChatMemoryOptions()

        // Run a message once more when a tool call can't be read.
        configuration.isRejectedToolCall = { isRejectedToolCall($0) }

        // Don't ask again about a folder the user has already added.
        configuration.isWorkspaceSaved = { [folders] path in
            folders.saved.contains { $0.path == path }
        }
        return configuration
    }

    /// The instructions, the rules for tools, and a limit on thinking.
    private static func setup(_ confirmations: ToolConfirmationPresenter)
        -> ChatSetup {
        var setup = ChatSetup(route: .chat,
                              instructions: "You are a helpful assistant.")

        // Ask the user before a tool changes their files or data, and
        // before it sends out text the assistant has read.
        setup.authorizer = ConfirmingToolAuthorizer(
            channel: confirmations,
            hostTools: .ask(atOrAbove: .mutate, by: .user))
        setup.asksBeforeSendingReadContent = true

        // The most the model may think before each answer or tool call.
        setup.options.thinkingBudget = 6_000
        return setup
    }

    // MARK: The tools

    /// Apple's on-device model picks up to six tools for each message.
    private static var toolPicker: DynamicTools {
        .matching(SystemToolMatcher(),
                  options: ToolMatchingOptions(maxTools: 6,
                                               additionThreshold: nil))
    }

    /// The clock, and documents and files in the chat's own folder and
    /// the folders the user has added.
    private func addTools(for id: UUID) {
        let files = store.files(id)
        let added = folders.resolved()
        let main = folders.defaultID
        lab.tools.add(ClockPlugin(), enabled: true)
        lab.tools.add(DocumentsPlugin(root: files, workspaces: added,
                                      defaultWorkspace: main),
                      enabled: true)
        lab.tools.add(WorkspacesPlugin(scratch: files, workspaces: added,
                                       defaultWorkspace: main),
                      enabled: true)
    }

    /// The user picked a folder from the card in the chat.
    func addFolder(_ url: URL, access: Workspace.Access,
                   from card: ChatCard) {
        guard let chat, let folder = folders.add(url, access: access)
        else { return }
        addTools(for: chat.conversation)
        chat.complete(card, notice: "Added \(folder.id) (\(access.label)).",
                      resend: true)
    }

    // MARK: Quitting

    /// Stops a reply or a summary, and waits for the model to finish.
    /// Quitting while it's still running can crash.
    func stopForQuit() async {
        guard let chat, isReplying || chat.isCompacting else { return }
        if isReplying { chat.stop() }
        chat.cancelCompaction()
        await MLXModelProvider.stopGenerating()
        while isReplying || chat.isCompacting {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }
}

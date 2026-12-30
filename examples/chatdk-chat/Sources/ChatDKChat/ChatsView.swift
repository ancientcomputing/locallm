import SwiftUI
import LocalLMLabSDKCore
import LocalLMLabSDKComponents

struct ChatsView: View {
    @Bindable var chats: Chats
    @State private var deleting: UUID?

    var body: some View {
        NavigationSplitView {
            ChatSidebar(store: chats.store,
                        selection: chats.chat?.conversation,
                        open: { chats.open($0) },
                        delete: { deleting = $0 },
                        responding: chats.isReplying)
                .navigationSplitViewColumnWidth(min: 220, ideal: 250)
                .toolbar {
                    Button("New Chat", systemImage: "square.and.pencil") {
                        chats.newChat()
                    }
                    .disabled(chats.isReplying)
                }
        } detail: {
            if chats.needsDownload {
                DownloadView(chats: chats)
            } else if let chat = chats.chat {
                ChatView(chats: chats, chat: chat).id(chat.conversation)
            } else {
                ChatEmptyStateView(title: "ChatDK Chat",
                                   message: "Everything stays on this Mac.",
                                   newChat: { chats.newChat() })
            }
        }
        .toolConfirmationSheet(chats.confirmations)
        .confirmationDialog("Delete this chat and its files?",
                            isPresented: isSet($deleting),
                            presenting: deleting) { id in
            Button("Delete", role: .destructive) { chats.delete(id) }
        } message: { _ in
            Text("This can't be undone.")
        }
        .alert("Something went wrong",
               isPresented: isSet($chats.problem)) {
        } message: {
            Text(chats.problem ?? "")
        }
    }

    /// True while there's a value; closing the dialog clears it.
    private func isSet<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil },
                set: { if !$0 { value.wrappedValue = nil } })
    }
}

/// One chat: the conversation above, the message box below.
struct ChatView: View {
    let chats: Chats
    let chat: ChatController

    var body: some View {
        VStack(spacing: 0) {
            ChatTranscriptView(
                controller: chat,
                addWorkspace: {
                    chooseFolder($0, startingAt: $1, access: $2)
                },
                empty: { starter },
                replyExtras: { _ in EmptyView() },
                widget: { _ in EmptyView() },
                customCard: { _ in EmptyView() })
            ChatComposer(controller: chat, modelLabel: {
                ChatModelLabel("Ternary Bonsai 2.5", detail: "27B")
            })
        }
    }

    private var starter: some View {
        ChatStarterView(
            message: "Ask a question, or attach a file.",
            suggestions: [
                "What time is it in Tokyo?",
                "Write a packing list and save it as packing.md",
            ],
            send: { chat.send($0, attachments: []) })
    }

    /// The user's own pick is what gives the assistant the folder.
    private func chooseFolder(_ card: ChatCard, startingAt path: String,
                              access: Workspace.Access) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.directoryURL = URL(filePath: path)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        chats.addFolder(url, access: access, from: card)
    }
}

struct DownloadView: View {
    let chats: Chats

    var body: some View {
        VStack(spacing: 12) {
            Text("This chat uses Ternary Bonsai 2.5 27B, on your Mac.")
            if let progress = chats.progress {
                ProgressView(value: progress).frame(width: 240)
            } else {
                Button("Download (about 8 GB)") {
                    Task { await chats.download() }
                }
            }
        }
        .padding()
    }
}

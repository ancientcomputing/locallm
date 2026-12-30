import SwiftUI

@main
struct ChatDKChatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("ChatDK Chat", id: "chats") {
            ChatsView(chats: delegate.chats)
                .frame(minWidth: 720, minHeight: 520)
        }
        .defaultSize(width: 960, height: 720)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let chats = Chats()

    // `swift run` starts a plain program: this gives it a Dock icon and
    // the keyboard. An Xcode app project doesn't need it.
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate()
    }

    // Let the model stop before the app goes.
    func applicationShouldTerminate(_ sender: NSApplication)
        -> NSApplication.TerminateReply {
        Task {
            await chats.stopForQuit()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

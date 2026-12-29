// Receives a sign-in reply on this Mac, at http://127.0.0.1, instead of through the app's own platetoday:// link.
//
// Edge and Chrome 159 and later can show "The information you're about to submit is not secure" when a server's sign-in
// page sends the user on to an app link. They don't for 127.0.0.1. Copy this file into your own app if you want the same:
// docs/mcp-guide.md, "Edge and Chrome can warn when sign-in returns to your app".
//
// A sandboxed app needs the com.apple.security.network.server entitlement. Without it, start() throws and the app link
// stays in use.

import AppKit
import LocalLMLabSDKCore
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
        MCPOAuthFlow.redirectURI = "http://127.0.0.1:\(port.rawValue)/callback"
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
                    MCPOAuthRedirectListener.shared.handleRedirect(url)   // ignores a reply it isn't waiting for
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

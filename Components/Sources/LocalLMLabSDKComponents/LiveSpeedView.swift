import LocalLMLabSDKCore
import SwiftUI

/// A small speed readout for one model call: the call's output rate and the rate now, the time to the first
/// token, the prompt read, thinking against answer, and the speed helper's kept guesses. Draws a `LiveCallSpeed`
/// snapshot; a host redraws it from a `TimelineView` a few times a second.
///
/// Its layout never changes shape, and no spot changes what it shows: every row is always there and always the same
/// figure, with "–" until it has a value, and every line stays on one line, so a window sized to it keeps its size as
/// a call goes from reading the prompt to finished. The big figure has one fixed size.
public struct LiveSpeedView: View {
    let speed: LiveCallSpeed?
    let modelName: String?
    let debugBuild: Bool

    /// The smallest size that shows every row whole; a host's window shouldn't go below it.
    public static let minimumSize = CGSize(width: 300, height: 270)

    /// - Parameters:
    ///   - speed: the latest call's snapshot, or nil before any.
    ///   - modelName: the model's display name; its repo id when nil.
    ///   - debugBuild: adds a line saying debug builds read slow.
    public init(speed: LiveCallSpeed?, modelName: String? = nil, debugBuild: Bool = false) {
        self.speed = speed
        self.modelName = modelName
        self.debugBuild = debugBuild
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                line(modelName ?? speed?.model ?? "–").font(.headline).truncationMode(.middle)
                line(speed.map { "model call \($0.modelCall) · \(Self.phaseText($0.phase))" } ?? "waiting for a reply")
                    .font(.caption).foregroundStyle(.secondary)
            }
            bigRow
            line("Now " + Self.rate(speed.flatMap { $0.finishedAt == nil ? $0.recentTokensPerSecond : nil }))
            Divider()
            line(firstTokenText)
            line(promptText)
            line(outText)
            line("Guesses kept " + (speed?.draftAcceptedShare.map { "\(Int(($0 * 100).rounded()))%" } ?? "–"))
            Spacer(minLength: 0)
            if debugBuild {
                line("Debug build: speeds read about 20% low.").font(.caption2).foregroundStyle(.orange)
            }
        }
        .padding(12)
        .frame(minWidth: Self.minimumSize.width, maxWidth: .infinity, minHeight: Self.minimumSize.height,
               maxHeight: .infinity, alignment: .topLeading)
        .monospacedDigit()
    }

    // MARK: Rows

    /// The big figure, always the same one: the call's output rate (its average so far, then the call's once it
    /// ends); "–" until the first token.
    private var bigRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(speed?.averageTokensPerSecond.map { String(format: "%.1f", $0) } ?? "–")
                .font(.system(size: 40, weight: .semibold)).lineLimit(1)
            Text("tok/s out, this call").font(.caption).foregroundStyle(.secondary).lineLimit(1).layoutPriority(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var firstTokenText: String {
        let first = speed?.timeToFirstToken.map { String(format: "%.2f s", $0) } ?? "–"
        let read = (speed?.promptTokensPerSecond ?? readRateSoFar).map { "\(Int($0.rounded()).formatted()) tok/s" } ?? "–"
        return "First token \(first) · prompt read at \(read)"
    }

    /// While the prompt is read: tokens read so far over the time since the call started.
    private var readRateSoFar: Double? {
        guard let speed, speed.phase == .readingPrompt, speed.readTokens > 0 else { return nil }
        let seconds = Date().timeIntervalSince(speed.startedAt)
        return seconds > 0 ? Double(speed.readTokens) / seconds : nil
    }

    /// How much of the prompt has been read, of what had to be (counting up while it's read), and what was restored.
    private var promptText: String {
        guard let speed else { return "Prompt – of – read · – restored" }
        let read = speed.phase == .readingPrompt ? speed.readTokens : speed.newPromptTokens
        return "Prompt \(read.formatted()) of \(speed.newPromptTokens.formatted()) read · "
            + "\(speed.restoredTokens.formatted()) restored"
    }

    private var outText: String {
        guard let speed, speed.generatedTokens > 0 else { return "Out – (thinking – · answer –)" }
        return "Out \(speed.generatedTokens.formatted()) (thinking \(speed.thinkingTokens.formatted())"
            + " · answer \(speed.answerTokens.formatted()))"
    }

    /// One line, cut short with "…" rather than wrapped or widened.
    private func line(_ text: String) -> some View {
        Text(text).lineLimit(1).truncationMode(.tail)
    }

    static func rate(_ value: Double?) -> String {
        value.map { String(format: "%.1f tok/s", $0) } ?? "– tok/s"
    }

    static func phaseText(_ phase: LiveCallSpeed.Phase) -> String {
        switch phase {
        case .readingPrompt: "reading the prompt"
        case .thinking: "thinking"
        case .answering: "answering"
        case .callingTool: "calling a tool"
        case .finished: "finished"
        @unknown default: ""
        }
    }
}

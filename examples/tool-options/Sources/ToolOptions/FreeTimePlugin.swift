import EventKit
import Foundation
import FoundationModels
import LocalLMLabSDKCore

// A new action, "find free time", as a plug-in of the app's own. Adding an action to the built-in Calendar itself
// isn't in 3.1: for that, fork the open tools package and add the tool next to Calendar's (its source is in Tools/).
// As its own plug-in it gets the same treatment as the built-in ones: picked per message, its permission asked when
// it's first called, and its calls rated and shown. It reads through the SDK's shared store and never asks for access.

struct FreeTimePlugin: ToolPlugin {
    let id: PluginID = "example.freetime"
    let displayName = "Free time"
    let card = CapabilityCard(
        summary: "Find free time in the user's calendar: open slots on a day, long enough for a meeting.",
        keywords: ["free time", "free slot", "available", "when am I free", "open time"])
    let requiredPermissions: Set<PluginPermission> = [.calendar]
    func makeTools() -> [any Tool] { [FindFreeTimeTool()] }
}

struct FindFreeTimeTool: Tool, ImpactRatedTool, ToolStatusTextProviding {
    let name = "findFreeTime"
    let description = "Finds open time on one day in the user's calendar, between a start and end of day, at least as long as asked. Read-only."
    var impact: ToolImpact { .read }

    @Generable struct Arguments {
        @Guide(description: "The day, yyyy-MM-dd.") var date: String
        @Guide(description: "The shortest slot worth listing, in minutes. Defaults to 30.") var minutes: Int?
        @Guide(description: "When the day starts, 24-hour HH:mm. Defaults to 09:00.") var dayStart: String?
        @Guide(description: "When the day ends, 24-hour HH:mm. Defaults to 18:00.") var dayEnd: String?
    }

    func statusText(for arguments: GeneratedContent?) -> ToolStatusText? {
        ToolStatusText(doing: "Looking for free time", done: "Looked for free time")
    }

    func call(arguments: Arguments) async throws -> String {
        guard SystemPermissions.isAuthorized(.calendar) else { return "Error: Calendar access isn't granted." }
        let parse = DateFormatter()
        parse.dateFormat = "yyyy-MM-dd HH:mm"
        guard let start = parse.date(from: "\(arguments.date) \(arguments.dayStart ?? "09:00")"),
              let end = parse.date(from: "\(arguments.date) \(arguments.dayEnd ?? "18:00")"), start < end else {
            return "Error: give date as yyyy-MM-dd and the day's start and end as HH:mm, the start before the end."
        }
        let minutes = max(arguments.minutes ?? 30, 5)
        let store = SystemPermissions.calendarStore
        let busy = store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
            .filter { !$0.isAllDay && $0.availability != .free }
            .map { (max($0.startDate, start), min($0.endDate, end)) }
            .sorted { $0.0 < $1.0 }
        var free: [(Date, Date)] = []
        var cursor = start
        for (from, to) in busy {
            if from.timeIntervalSince(cursor) >= Double(minutes * 60) { free.append((cursor, from)) }
            cursor = max(cursor, to)
        }
        if end.timeIntervalSince(cursor) >= Double(minutes * 60) { free.append((cursor, end)) }
        let time = DateFormatter()
        time.dateFormat = "HH:mm"
        guard !free.isEmpty else { return "No free slot of \(minutes) minutes or more on \(arguments.date) between \(time.string(from: start)) and \(time.string(from: end))." }
        return "Free on \(arguments.date): " + free.map { "\(time.string(from: $0.0))–\(time.string(from: $0.1))" }.joined(separator: ", ")
    }
}

import Foundation
import LocalLMLabSDKCore
import FoundationModels

// Ready-to-use FoundationModels Tools wrapping RemindersAccess. See
// CalendarTools.swift's file-level comment for the "Path A vs Path B"
// framing — everything there applies here too.
//
// The model has no built-in notion of "today" — Core doesn't inject
// anything into the session on its own (raw in, raw out; see
// the SDK guide), so a relative phrase like "tomorrow"
// can resolve to the wrong day, or even the wrong year, unless your host
// app's system prompt or session state grounds it. Pairing these tools with
// ClockTool (getCurrentTime), or otherwise telling the model today's date,
// is the practical mitigation.

@available(macOS 26.0, *)
struct GetUpcomingRemindersTool: Tool {
    // The first sentence is all `SystemToolMatcher`'s tool step reads (`short`): "Lists Reminders." alone left
    // "What did I finish this week?" with no Reminders tool.
    public static let defaultDescription = "Lists the user's reminders and to-dos, open ones (overdue, due over the next N days, or with no due date) or ones completed over the last N days, with title, due date and list name. N defaults to 7, at most 366. Use it to find a reminder before changing or deleting it, or a completed one to mark open again. Read-only; cannot create, modify, or delete reminders. Requires Reminders access to have been granted first."

    public let name = "getUpcomingReminders"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "How many days to look through: ahead for open reminders, back for completed ones. Defaults to 7 if omitted; at most 366.")
        public var days: Int?
        @Guide(description: "\"open\" (the default) or \"completed\".", .anyOf(["open", "completed"]))
        public var status: String?

        public init(days: Int? = nil, status: String? = nil) {
            self.days = days
            self.status = status
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        let days = min(max(arguments.days ?? SearchWindow.defaultDays, 1), SearchWindow.maxDays)
        let cut = (arguments.days ?? 0) > SearchWindow.maxDays ? " (Only \(SearchWindow.maxDays) days are listed at a time.)" : ""
        if arguments.status?.lowercased() == "completed" {
            let done = await RemindersAccess.completedReminders(days: days)
            guard !done.isEmpty else { return "No reminders were completed in the last \(days) day(s)." + cut }
            return done.prefix(SearchWindow.maxListed).map(Self.line).joined(separator: "\n") + SearchWindow.more(done.count) + cut
        }
        let reminders = await RemindersAccess.openReminders(days: days)
        guard !reminders.isEmpty else {
            return "No open reminders: none overdue, none due in the next \(days) day(s), none without a due date." + cut
        }
        // No identifier in this output — see CalendarTools.swift's
        // file-level comment for why updateReminder/deleteReminder resolve
        // by title(+date) instead.
        return reminders.prefix(SearchWindow.maxListed).map(Self.line).joined(separator: "\n") + SearchWindow.more(reminders.count) + cut
    }

    static func line(_ reminder: RemindersAccess.ReminderSummary) -> String {
        if let completed = reminder.completed {
            return "\(reminder.title) — completed \(completed)" + (reminder.dueDate.map { ", was due \($0)" } ?? "") + " (\(reminder.list))"
        }
        return switch (reminder.timing, reminder.dueDate) {
        case (.overdue?, let due?): "\(reminder.title) — overdue, was due \(due) (\(reminder.list))"
        case (_, let due?): "\(reminder.title) — due \(due) (\(reminder.list))"
        case (_, nil): "\(reminder.title) — no due date (\(reminder.list))"
        }
    }
}

@available(macOS 26.0, *)
struct AddReminderTool: Tool {
    public static let defaultDescription = "Creates a new Reminder with a title and an optional due date/time. To change an existing reminder (its due date, time or title), use updateReminder instead. Requires Reminders access to have been granted first. It can't set notes, priority, a repeat, an earlier alert or a list other than the default: if the user asks for one of these, create the reminder without it and say plainly what wasn't set."

    public let name = "addReminder"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "The reminder's title.")
        public var title: String
        @Guide(description: "Due date in yyyy-MM-dd format, e.g. \"2026-07-24\". Omit for no due date.")
        public var date: String?
        @Guide(description: "Due time in 24-hour HH:mm format, e.g. \"19:00\" for 7pm. Omit for a date-only reminder with no specific time.")
        public var time: String?

        public init(title: String, date: String? = nil, time: String? = nil) {
            self.title = title
            self.date = date
            self.time = time
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        let title = arguments.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            return "Error: a title is required."
        }
        var dueDateComponents: DateComponents?
        if let date = arguments.date, !date.isEmpty {
            guard let parsed = parseDateComponents(date) else {
                return dateFailure(date, "Error: could not parse the given due date. Use \"yyyy-MM-dd\".")
            }
            var components = parsed
            if let time = arguments.time, !time.isEmpty {
                guard let timeParsed = parseTimeComponents(time) else {
                    return "Error: could not parse the given due time. Use \"HH:mm\" (24-hour)."
                }
                components.hour = timeParsed.hour
                components.minute = timeParsed.minute
            }
            dueDateComponents = components
        }

        let existing = await RemindersAccess.openReminders(titled: title)
        let result = RemindersAccess.addReminder(title: title, dueDateComponents: dueDateComponents)
        if let error = result.error {
            return "Error: \(error)"
        }
        guard result.success else {
            return "Error: could not create the reminder."
        }
        return "Created reminder \"\(title)\"." + (existing.first.map { Self.duplicateNote(due: $0) } ?? "")
    }

    /// Added anyway (people keep several "Pay rent" reminders), but a change asked as a new reminder leaves two, so the
    /// model is told about the one already there.
    static func duplicateNote(due: String?) -> String {
        " Note: an open reminder with this title already existed (\(due.map { "due \($0)" } ?? "no due date")). "
            + "If the user meant to change that one, delete the new one with deleteReminder and change the existing one "
            + "with updateReminder."
    }
}

// Modifies an existing reminder, found by title(+due date) — not an opaque
// id, same reasoning as UpdateCalendarEventTool. date is optional here
// (unlike Calendar's, which is required): a reminder may have no due date
// at all, and a unique-enough title doesn't need one to disambiguate.
@available(macOS 26.0, *)
struct UpdateReminderTool: Tool {
    public static let defaultDescription = "Modifies an existing Reminder — title, due date/time, and/or completion status. Identify it by its exact title, as shown by getUpcomingReminders (not an id); include its current due date too if you know it, to disambiguate reminders that share a title. Each new* field is independently optional: provide only the ones you're changing. It can't change notes, priority, the repeat or the list: say so plainly if the user asks."

    public let name = "updateReminder"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "The exact title of the existing reminder to modify, exactly as shown by getUpcomingReminders.")
        public var title: String
        @Guide(description: "The reminder's CURRENT due date, in yyyy-MM-dd format, exactly as shown by getUpcomingReminders — used only to disambiguate if more than one reminder shares this title. Omit if the title is already unique. Do NOT put a new/destination date here, even if the user is asking to change the due date — that goes in newDate instead. This field must always be the date the reminder is CURRENTLY due.")
        public var currentDate: String?
        @Guide(description: "New title. Omit to leave the title unchanged.")
        public var newTitle: String?
        @Guide(description: "The NEW due date, in yyyy-MM-dd format — required whenever the user is asking to change the due date, e.g. \"change the due date to the 24th\". This must be the requested destination date, converted from what the user asked for — do not put it in currentDate. Omit entirely to leave the due date unchanged and change only the time.")
        public var newDate: String?
        @Guide(description: "The NEW due time, in 24-hour HH:mm format — e.g. if the user says \"change it to 3pm\", this must be \"15:00\". This must be the requested destination time, converted from what the user asked for — never copy the reminder's existing due time, that would leave it unchanged and is wrong. Omit entirely to leave the due time unchanged and change only the date. If the reminder currently has no due date, give newDate as well (today's date for \"today at 2pm\"); a time alone on an undated reminder is taken as today.")
        public var newTime: String?
        @Guide(description: "Mark the reminder completed (true) or incomplete (false). Omit to leave completion status unchanged.")
        public var isCompleted: Bool?

        public init(title: String, currentDate: String? = nil, newTitle: String? = nil, newDate: String? = nil, newTime: String? = nil, isCompleted: Bool? = nil) {
            self.title = title
            self.currentDate = currentDate
            self.newTitle = newTitle
            self.newDate = newDate
            self.newTime = newTime
            self.isCompleted = isCompleted
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        var dueDateComponents: DateComponents?
        if let currentDate = arguments.currentDate, !currentDate.isEmpty {
            guard let parsed = parseDateComponents(currentDate) else {
                return dateFailure(currentDate, "Error: could not parse the given current due date. Use \"yyyy-MM-dd\".")
            }
            dueDateComponents = parsed
        }
        var newDateComponents: DateComponents?
        if let newDate = arguments.newDate, !newDate.isEmpty {
            guard let parsed = parseDateComponents(newDate) else {
                return dateFailure(newDate, "Error: could not parse the given new due date. Use \"yyyy-MM-dd\".")
            }
            newDateComponents = parsed
        }
        var newTimeComponents: DateComponents?
        if let newTime = arguments.newTime, !newTime.isEmpty {
            guard let parsed = parseTimeComponents(newTime) else {
                return "Error: could not parse the given new due time. Use \"HH:mm\" (24-hour)."
            }
            newTimeComponents = parsed
        }

        let result = await RemindersAccess.updateReminder(title: arguments.title, dueDate: dueDateComponents, newTitle: arguments.newTitle, newDate: newDateComponents, newTime: newTimeComponents, isCompleted: arguments.isCompleted)
        if let error = result.error {
            return "Error: \(error)"
        }
        guard result.success else {
            return "Error: could not update the reminder."
        }
        if let note = result.note {
            return "Updated reminder \"\(arguments.title)\" (\(note))."
        }
        return "Updated reminder \"\(arguments.title)\"."
    }
}

@available(macOS 26.0, *)
struct DeleteReminderTool: Tool {
    public static let defaultDescription = "Permanently deletes an existing Reminder. Identify it by its exact title, as shown by getUpcomingReminders; include its due date too if you know it, to disambiguate reminders that share a title. This cannot be undone."

    public let name = "deleteReminder"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "The exact title of the reminder to delete, exactly as shown by getUpcomingReminders.")
        public var title: String
        @Guide(description: "The reminder's due date, in yyyy-MM-dd format, if known — only needed to disambiguate reminders that share a title.")
        public var currentDate: String?

        public init(title: String, currentDate: String? = nil) {
            self.title = title
            self.currentDate = currentDate
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        var dueDateComponents: DateComponents?
        if let currentDate = arguments.currentDate, !currentDate.isEmpty {
            guard let parsed = parseDateComponents(currentDate) else {
                return dateFailure(currentDate, "Error: could not parse the given due date. Use \"yyyy-MM-dd\".")
            }
            dueDateComponents = parsed
        }

        let result = await RemindersAccess.deleteReminder(title: arguments.title, dueDate: dueDateComponents)
        if let error = result.error {
            return "Error: \(error)"
        }
        guard result.success else {
            return "Error: could not delete the reminder."
        }
        if let note = result.note { return "Deleted reminder \"\(arguments.title)\" (\(note))." }
        return "Deleted reminder \"\(arguments.title)\"."
    }
}

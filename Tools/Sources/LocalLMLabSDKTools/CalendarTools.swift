import Foundation
import LocalLMLabSDKCore
import FoundationModels

// Ready-to-use FoundationModels Tools wrapping CalendarAccess — the "Path A"
// option described in the SDK guide: drop these
// straight into a LanguageModelSession's tools array instead of hand-writing
// your own adapter around CalendarAccess (still available and fully
// supported as "Path B" for apps that want their own tool names/schemas).
//
// Unlike ClockTool/WeatherTool, these run in-process against EventKit — no
// IPC, no JSON decode step — but the tool-calling guidance below (title+date
// lookup, the currentDate/newDate naming split, independently-optional new*
// fields) is copied verbatim from LocalLM Lab's own app-side tools
// (macos-localai-playground/Sources/LocalAIPlayground/Connectors.swift),
// where every one of these phrasings was tuned against a real, observed
// on-device model failure. Don't paraphrase it away.
//
// UpdateCalendarEventTool/DeleteCalendarEventTool take no permission or
// "Full Access" gate of their own — per §9's SDK philosophy, that decision
// belongs entirely to your host app: include them in the tools array (or
// don't) based on whatever gate your own UI provides.

@available(macOS 26.0, *)
struct GetUpcomingEventsTool: Tool {
    public static let defaultDescription = "Lists Calendar events over a range of days: the next N days by default (7, at most 366), or from any date, past or future — title, start/end time, calendar name, and location. Read-only; cannot create, modify, or delete events. Requires Calendar access to have been granted first."

    public let name = "getUpcomingEvents"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "How many days to look through. Defaults to 7 if omitted; at most 366.")
        public var days: Int?
        @Guide(description: "The first day to look from, in yyyy-MM-dd format, e.g. \"2026-07-24\"; it may be in the past, for events already over. Omit to start now.")
        public var from: String?

        public init(days: Int? = nil, from: String? = nil) {
            self.days = days
            self.from = from
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        let window: SearchWindow
        switch SearchWindow.make(from: arguments.from, days: arguments.days) {
        case .success(let made): window = made
        case .failure(let error): return error.message
        }
        let events = CalendarAccess.events(from: window.start, to: window.end)
        guard !events.isEmpty else {
            return "No events found \(window.label)." + window.note
        }
        // No identifier in this output — see the file-level comment above:
        // updateEvent/deleteEvent resolve by title+date instead.
        let lines = events.prefix(SearchWindow.maxListed).map { event -> String in
            let when = event.isAllDay ? "all day on \(event.start)" : "\(event.start) to \(event.end)"
            var line = "\(event.title) — \(when) (\(event.calendar))"
            if let location = event.location, !location.isEmpty {
                line += " @ \(location)"
            }
            return line
        }
        return lines.joined(separator: "\n") + SearchWindow.more(events.count) + window.note
    }
}

/// The days a listing covers: from a given day's start (or now) for `days` days. More than `maxDays` is cut to it and
/// said, not refused: the model gets the first year and can ask for the next.
struct SearchWindow {
    static let defaultDays = 7
    static let maxDays = 366
    /// At most this many items in one listing; the rest are counted, so a year of a busy calendar doesn't fill the
    /// model's context.
    static let maxListed = 100

    struct Failure: Error { let message: String }

    let start: Date
    let end: Date
    let days: Int
    let startsNow: Bool
    /// Said after the listing when the range asked for was cut.
    let note: String

    var label: String {
        if startsNow { return "in the next \(days) day(s)" }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return "in the \(days) day(s) from \(formatter.string(from: start))"
    }

    static func make(from: String?, days asked: Int?, now: Date = Date(), calendar: Calendar = .current) -> Result<SearchWindow, Failure> {
        let days = min(max(asked ?? defaultDays, 1), maxDays)
        let note = (asked ?? 0) > maxDays ? " (Only \(maxDays) days are listed at a time: ask again from the day after the last one for more.)" : ""
        let trimmed = from?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let start: Date
        if trimmed.isEmpty {
            start = now
        } else {
            guard let components = parseDateComponents(trimmed), let day = calendar.date(from: components) else {
                return .failure(Failure(message: dateFailure(trimmed, "Error: could not parse \"from\". Use \"yyyy-MM-dd\".")))
            }
            start = calendar.startOfDay(for: day)
        }
        guard let end = calendar.date(byAdding: .day, value: days, to: start) else {
            return .failure(Failure(message: "Error: that range of days is out of bounds."))
        }
        return .success(SearchWindow(start: start, end: end, days: days, startsNow: trimmed.isEmpty, note: note))
    }

    static func more(_ count: Int) -> String {
        count > maxListed ? "\n…and \(count - maxListed) more. Ask for fewer days to see them." : ""
    }
}

/// A duration a model asked for that no event has (none, negative, or past a week) is refused, not clamped: the event
/// would quietly differ from what was asked, and `minutes * 60` past Int's range traps.
func durationError(_ minutes: Int?) -> String? {
    guard let minutes, !(1...10_080).contains(minutes) else { return nil }
    return "Error: durationMinutes must be between 1 and 10,080 (one week); \(minutes) isn't."
}

@available(macOS 26.0, *)
struct AddCalendarEventTool: Tool {
    public static let defaultDescription = "Creates a quick Calendar event with a title, date, time, and duration. No invitees are added — solo events only. To move or change an existing event, use updateCalendarEvent instead. Requires Calendar access to have been granted first. It can't set a place, notes, alerts, a repeat or an all-day event, or add to a calendar other than the default: if the user asks for one of these, create the event without it and say plainly what wasn't set."

    public let name = "addCalendarEvent"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "The event's title, e.g. \"Movie\".")
        public var title: String
        @Guide(description: "Event date in yyyy-MM-dd format, e.g. \"2026-07-24\".")
        public var date: String
        @Guide(description: "Event start time in 24-hour HH:mm format, e.g. \"19:00\" for 7pm.")
        public var time: String
        @Guide(description: "Event duration in minutes. Defaults to 60 if omitted.")
        public var durationMinutes: Int?

        public init(title: String, date: String, time: String, durationMinutes: Int? = nil) {
            self.title = title
            self.date = date
            self.time = time
            self.durationMinutes = durationMinutes
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        let title = arguments.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            return "Error: a title is required."
        }
        guard let startComponents = parseDateTimeComponents(date: arguments.date, time: arguments.time),
              let start = Calendar.current.date(from: startComponents) else {
            if parseTimeComponents(arguments.time) != nil {
                return dateFailure(arguments.date, "Error: could not parse the given date/time. Use \"yyyy-MM-dd\" and \"HH:mm\".")
            }
            return "Error: could not parse the given date/time. Use \"yyyy-MM-dd\" and \"HH:mm\"."
        }
        if let error = durationError(arguments.durationMinutes) { return error }
        if let skipped = skippedTimeFailure(start, asked: startComponents, date: arguments.date) { return skipped }
        let end = start.addingTimeInterval(TimeInterval((arguments.durationMinutes ?? 60) * 60))

        let existed = CalendarAccess.hasEvent(titled: title, on: start)
        let result = CalendarAccess.addEvent(title: title, start: start, end: end)
        if let error = result.error {
            return "Error: \(error)"
        }
        guard result.success else {
            return "Error: could not create the event."
        }
        return "Created event \"\(title)\" on \(arguments.date) at \(arguments.time)." + (existed ? Self.duplicateNote : "")
    }

    /// Added anyway (two "Lunch" events in a day happen), but "move it to 2pm" asked as a new event leaves two, so the
    /// model is told about the one already there.
    static let duplicateNote = " Note: an event with this title was already on the calendar that day. If the user meant "
        + "to move or change that one, delete the new one with deleteCalendarEvent and change the existing one with "
        + "updateCalendarEvent."
}

// Modifies an existing event, found by title+date (not an opaque id) — see
// CalendarAccess.resolveOneEvent's doc comment for why: some calendar
// backends' identifiers are long enough to blow the on-device model's
// context window just by appearing in a getUpcomingEvents listing, and the
// model has also proven unreliable at faithfully copying one across two
// tool calls. newTitle/newDate/newTime/durationMinutes are each
// independently optional: omit a field to leave it unchanged.
@available(macOS 26.0, *)
struct UpdateCalendarEventTool: Tool {
    public static let defaultDescription = "Modifies an existing Calendar event — title and/or date/time/duration. Identify it by its exact title and its current date, both as shown by getUpcomingEvents (not an id). Each new* field is independently optional: provide only the ones you're changing (e.g. newTime alone to reschedule within the same day), and the rest keep their current value. It can't change a place, notes, alerts, the repeat or the calendar, and for a repeating event it changes only the one on currentDate: say so plainly if the user asks for more."

    public let name = "updateCalendarEvent"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "The exact title of the existing event to modify, exactly as shown by getUpcomingEvents.")
        public var title: String
        @Guide(description: "The event's CURRENT date, in yyyy-MM-dd format, exactly as shown by getUpcomingEvents — used only to find the right event (the same title can appear on different days). Do NOT put a new/destination date here, even if the user is asking to change the date — that goes in newDate instead. This field must always be the date the event is CURRENTLY on.")
        public var currentDate: String
        @Guide(description: "The event's CURRENT start time, HH:mm, as getUpcomingEvents shows it. Only needed when two events with this title are on that date; omit otherwise.")
        public var currentTime: String?
        @Guide(description: "New title. Omit to leave the title unchanged.")
        public var newTitle: String?
        @Guide(description: "The NEW date to move the event to, in yyyy-MM-dd format — required whenever the user is asking to change the date, e.g. \"change the date to the 24th\" or \"move it to tomorrow\". This must be the requested destination date, converted from what the user asked for — do not put it in currentDate. Omit entirely to keep the event on its current date and change only its time.")
        public var newDate: String?
        @Guide(description: "The NEW start time to move the event to, in 24-hour HH:mm format — e.g. if the user says \"change it to 3pm\", this must be \"15:00\". This must be the requested destination time, converted from what the user asked for — never copy the event's existing start time, that would leave the event unchanged and is wrong. Omit entirely to keep the event at its current time and change only its date.")
        public var newTime: String?
        @Guide(description: "New event duration in minutes. Omit to keep the event's current duration.")
        public var durationMinutes: Int?

        public init(title: String, currentDate: String, currentTime: String? = nil, newTitle: String? = nil, newDate: String? = nil,
                    newTime: String? = nil, durationMinutes: Int? = nil) {
            self.title = title
            self.currentDate = currentDate
            self.currentTime = currentTime
            self.newTitle = newTitle
            self.newDate = newDate
            self.newTime = newTime
            self.durationMinutes = durationMinutes
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        guard let onDate = parseDateComponents(arguments.currentDate) else {
            return dateFailure(arguments.currentDate, "Error: could not parse the given current date. Use \"yyyy-MM-dd\".")
        }
        var newDateComponents: DateComponents?
        if let newDate = arguments.newDate, !newDate.isEmpty {
            guard let parsed = parseDateComponents(newDate) else {
                return dateFailure(newDate, "Error: could not parse the given new date. Use \"yyyy-MM-dd\".")
            }
            newDateComponents = parsed
        }
        var newTimeComponents: DateComponents?
        if let newTime = arguments.newTime, !newTime.isEmpty {
            guard let parsed = parseTimeComponents(newTime) else {
                return "Error: could not parse the given new time. Use \"HH:mm\" (24-hour)."
            }
            newTimeComponents = parsed
        }

        if let error = durationError(arguments.durationMinutes) { return error }
        var atTime: DateComponents?
        if let currentTime = arguments.currentTime?.trimmingCharacters(in: .whitespaces), !currentTime.isEmpty {
            guard let parsed = parseTimeComponents(currentTime) else { return "Error: could not parse the given current time. Use \"HH:mm\" (24-hour)." }
            atTime = parsed
        }
        let result = CalendarAccess.updateEvent(title: arguments.title, onDate: onDate, atTime: atTime, newTitle: arguments.newTitle, newDate: newDateComponents, newTime: newTimeComponents, durationMinutes: arguments.durationMinutes)
        if let error = result.error {
            return "Error: \(error)"
        }
        guard result.success else {
            return "Error: could not update the event."
        }
        return "Updated event \"\(arguments.title)\" (was on \(arguments.currentDate))."
    }
}

@available(macOS 26.0, *)
struct DeleteCalendarEventTool: Tool {
    public static let defaultDescription = "Permanently deletes an existing Calendar event. Identify it by its exact title and date, both as shown by getUpcomingEvents. This cannot be undone. For a repeating event it deletes only the one on that date."

    public let name = "deleteCalendarEvent"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "The exact title of the event to delete, exactly as shown by getUpcomingEvents.")
        public var title: String
        @Guide(description: "The event's current date, in yyyy-MM-dd format, exactly as shown by getUpcomingEvents.")
        public var currentDate: String
        @Guide(description: "The event's start time, HH:mm, as getUpcomingEvents shows it. Only needed when two events with this title are on that date; omit otherwise.")
        public var currentTime: String?

        public init(title: String, currentDate: String, currentTime: String? = nil) {
            self.title = title
            self.currentDate = currentDate
            self.currentTime = currentTime
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        guard let onDate = parseDateComponents(arguments.currentDate) else {
            return dateFailure(arguments.currentDate, "Error: could not parse the given current date. Use \"yyyy-MM-dd\".")
        }
        var atTime: DateComponents?
        if let currentTime = arguments.currentTime?.trimmingCharacters(in: .whitespaces), !currentTime.isEmpty {
            guard let parsed = parseTimeComponents(currentTime) else { return "Error: could not parse the given time. Use \"HH:mm\" (24-hour)." }
            atTime = parsed
        }
        let result = CalendarAccess.deleteEvent(title: arguments.title, onDate: onDate, atTime: atTime)
        if let error = result.error {
            return "Error: \(error)"
        }
        guard result.success else {
            return "Error: could not delete the event."
        }
        return "Deleted event \"\(arguments.title)\" (was on \(arguments.currentDate))."
    }
}

// Shared by CalendarTools/RemindersTools — independent date-only/time-only
// parsers, since an update can legitimately change just the date or just
// the time (unlike creating a new item, which needs both together).
func parseDateComponents(_ date: String) -> DateComponents? {
    let parts = date.split(separator: "-")
    guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
          (1...12).contains(month), (1...daysIn(month: month, year: year)).contains(day) else {
        return nil
    }
    return DateComponents(year: year, month: month, day: day)
}

/// The days `month` has in `year` (Gregorian). Day 1–31 in any month was accepted, and February 30, 2027 became an
/// event on March 2.
func daysIn(month: Int, year: Int) -> Int {
    let gregorian = Calendar(identifier: .gregorian)
    guard let first = gregorian.date(from: DateComponents(year: year, month: month, day: 1)),
          let range = gregorian.range(of: .day, in: .month, for: first) else { return 31 }
    return range.count
}

/// What to tell the model when `date` didn't parse: that the day doesn't exist, when it's well formed but past the
/// month's end ("2027-02-30"), else `fallback`.
func dateFailure(_ date: String, _ fallback: String) -> String {
    let parts = date.split(separator: "-")
    guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
          (1...12).contains(month), (29...31).contains(day) else { return fallback }
    let days = daysIn(month: month, year: year)
    guard day > days else { return fallback }
    let name = DateFormatter().monthSymbols[month - 1]
    return "Error: \(date) doesn't exist: \(name) \(year) has \(days) days. Nothing was changed; ask the user which day they mean."
}

/// When `start` isn't the clock time asked for: that time doesn't exist that day, skipped by a clock change
/// ("02:30" on the night clocks go forward), and the event would have been put an hour later without a word.
func skippedTimeFailure(_ start: Date, asked: DateComponents, date: String) -> String? {
    let got = Calendar.current.dateComponents([.hour, .minute], from: start)
    guard let hour = asked.hour, let minute = asked.minute, got.hour != hour || got.minute != minute else { return nil }
    return "Error: \(String(format: "%02d:%02d", hour, minute)) doesn't exist on \(date): the clocks change that night. "
        + "Nothing was changed; ask the user which time they mean."
}

func parseTimeComponents(_ time: String) -> DateComponents? {
    let parts = time.split(separator: ":")
    // Ranges are checked here because EventKit raises (and the app dies) on
    // components like 24:00 or 9:60 rather than reporting them.
    guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]),
          (0...23).contains(hour), (0...59).contains(minute) else {
        return nil
    }
    return DateComponents(hour: hour, minute: minute)
}

func parseDateTimeComponents(date: String, time: String) -> DateComponents? {
    guard var components = parseDateComponents(date), let timeComponents = parseTimeComponents(time) else {
        return nil
    }
    components.hour = timeComponents.hour
    components.minute = timeComponents.minute
    return components
}

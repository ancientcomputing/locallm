import AppKit
import EventKit
import Foundation
import LocalLMLabSDKCore

// Reminders connector — second permission-gated connector, following the
// exact pattern Calendar established (see CalendarAccess.swift and
// docs/requirements-connectors.md's "Phase 3" roadmap). Same EventKit
// framework, separate entity type (.reminder vs .event) and separate
// full-access API.
@available(macOS 26.0, *)
enum RemindersAccess {
    /// The SDK's shared store: asking for access, and replacing the store after a grant, are
    /// `SystemPermissions`'s, never this package's.
    static var store: EKEventStore { SystemPermissions.remindersStore }

    public static var authorizationStatus: EKAuthorizationStatus {
        EKEventStore.authorizationStatus(for: .reminder)
    }

    public static var isAuthorized: Bool {
        authorizationStatus == .fullAccess
    }




    public struct ReminderSummary: Codable, Sendable {
        // EKReminder.calendarItemIdentifier — kept here for any SDK
        // consumer that wants it directly, but NOT what updateReminder/
        // deleteReminder below use to find a reminder (they resolve by
        // title+due date instead — see CalendarAccess's resolveOneEvent
        // doc comment for the same reasoning, which applies identically
        // here).
        public var calendarItemIdentifier: String
        public var title: String
        public var dueDate: String?
        public var list: String
        public var isCompleted: Bool
        public var priority: Int
        /// Overdue, due in the window asked for, or no due date; nil from code that predates it.
        public var timing: Timing?
        /// When it was completed, for a completed reminder.
        public var completed: String? = nil
        /// What the 3.1 tools' option groups can set, so a listing can show it back: the repeat as
        /// `CalendarEdits.describe` words it, alerts in minutes before the due time, notes and link.
        public var repeats: String? = nil
        public var alertMinutes: [Int] = []
        public var notes: String? = nil
        public var url: String? = nil
        /// A developer's options' parts of the line (`ReminderOption.describe`).
        public var extras: [String] = []
    }

    /// A reminder as a listing shows it; `due` is its due date resolved, `timing` and `completed` the caller's.
    static func summary(of reminder: EKReminder, due: Date?, timing: Timing?, completed: String? = nil,
                        describers: [ReminderOption] = []) -> ReminderSummary {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = reminder.dueDateComponents?.hour == nil ? .none : .short
        return ReminderSummary(
            calendarItemIdentifier: reminder.calendarItemIdentifier,
            title: reminder.title ?? "(untitled)",
            dueDate: due.map { formatter.string(from: $0) },
            list: reminder.calendar.title,
            isCompleted: reminder.isCompleted,
            priority: reminder.priority,
            timing: timing,
            completed: completed,
            repeats: reminder.recurrenceRules?.first.map(CalendarEdits.describe),
            alertMinutes: (reminder.alarms ?? []).compactMap { $0.absoluteDate == nil ? Int(-$0.relativeOffset / 60) : nil },
            notes: reminder.notes,
            url: reminder.url?.absoluteString,
            extras: describers.compactMap { $0.describe?(reminder) })
    }

    /// Whether `reminder` has `text` in its title or notes (case-insensitive); true when there's no text.
    static func matches(_ reminder: EKReminder, text: String?) -> Bool {
        guard let text, !text.isEmpty else { return true }
        return [reminder.title, reminder.notes].contains { $0?.localizedCaseInsensitiveContains(text) == true }
    }

    public enum Timing: String, Codable, Sendable {
        case overdue, upcoming, noDueDate
    }

    /// Where a reminder due at `due` falls, or nil when it's due after `end`. A date-only reminder is overdue only once
    /// its day has passed: one due today, with no time, is still upcoming all day.
    static func timing(of due: DateComponents?, now: Date, end: Date, calendar: Calendar = .current) -> Timing? {
        guard let due, let date = calendar.date(from: due) else { return .noDueDate }
        if due.hour == nil {
            let day = calendar.startOfDay(for: date)
            if day < calendar.startOfDay(for: now) { return .overdue }
            return day <= end ? .upcoming : nil
        }
        if date < now { return .overdue }
        return date <= end ? .upcoming : nil
    }

    /// At most this many overdue reminders, and as many without a due date, in a listing: someone with years of old
    /// reminders would otherwise fill the model's context. The most recently overdue come first.
    static let maxOverdueOrUndated = 15

    // Reminder fetching is callback-based (fetchReminders(matching:completion:))
    // rather than synchronous like Calendar's events(matching:), so this
    // bridges into async with a continuation — LocalToolServer's handler
    // already runs off the accept loop's per-connection thread, so blocking
    // here to await the result is fine.
    public static func upcomingReminders(days: Int) async -> [ReminderSummary] {
        await openReminders(days: min(days, 30))
    }

    /// Open reminders: overdue (capped), due in the next `days` days (1 to `SearchWindow.maxDays`), and undated (capped).
    public static func openReminders(days: Int) async -> [ReminderSummary] {
        await openReminders(days: days, lists: nil, text: nil)
    }

    /// Open reminders as `openReminders(days:)` lists them, only in `lists` (nil: every list) and with `text` in the
    /// title or notes (nil: all), filtered before the caps so a match among years of old ones is still listed.
    static func openReminders(days: Int, lists: [EKCalendar]?, text: String?, describers: [ReminderOption] = []) async -> [ReminderSummary] {
        let clampedDays = max(1, min(days, SearchWindow.maxDays))
        let start = Date()
        guard let end = Calendar.current.date(byAdding: .day, value: clampedDays, to: start) else {
            return []
        }
        // Every open reminder, then sorted out here: a window from now left out overdue reminders (one due "today" with
        // no time counts as due at midnight) and undated ones, so a reminder the user had just added couldn't be
        // found to change, and the model added another (Yet Another Chat, 2026-10-29).
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: lists)

        let summaries: [ReminderSummary] = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { fetched in
                let calendar = Calendar.current
                let dated = (fetched ?? []).filter { matches($0, text: text) }.map { reminder in
                    (reminder, reminder.dueDateComponents.flatMap { calendar.date(from: $0) })
                }
                let mapped = dated.compactMap { reminder, due -> (ReminderSummary, Date?)? in
                    guard let timing = timing(of: reminder.dueDateComponents, now: start, end: end) else { return nil }
                    return (summary(of: reminder, due: due, timing: timing, describers: describers), due)
                }
                let overdue = mapped.filter { $0.0.timing == .overdue }.sorted { ($0.1 ?? .distantPast) > ($1.1 ?? .distantPast) }
                let upcoming = mapped.filter { $0.0.timing == .upcoming }.sorted { ($0.1 ?? .distantFuture) < ($1.1 ?? .distantFuture) }
                let undated = mapped.filter { $0.0.timing == .noDueDate }
                let listed = Array(overdue.prefix(maxOverdueOrUndated)) + upcoming + Array(undated.prefix(maxOverdueOrUndated))
                continuation.resume(returning: listed.map(\.0))
            }
        }

        return summaries
    }

    /// Reminders completed in the last `days` days (1 to `SearchWindow.maxDays`), most recent first: what was done,
    /// and the one to mark open again.
    public static func completedReminders(days: Int) async -> [ReminderSummary] {
        await completedReminders(days: days, lists: nil, text: nil)
    }

    /// Completed reminders as `completedReminders(days:)` lists them, only in `lists` and with `text` (nil: all).
    static func completedReminders(days: Int, lists: [EKCalendar]?, text: String?, describers: [ReminderOption] = []) async -> [ReminderSummary] {
        let end = Date()
        guard let start = Calendar.current.date(byAdding: .day, value: -max(1, min(days, SearchWindow.maxDays)), to: end) else {
            return []
        }
        let predicate = store.predicateForCompletedReminders(withCompletionDateStarting: start, ending: end, calendars: lists)
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { fetched in
                let calendar = Calendar.current
                let done = (fetched ?? []).filter { matches($0, text: text) }
                    .sorted { ($0.completionDate ?? .distantPast) > ($1.completionDate ?? .distantPast) }
                continuation.resume(returning: done.map { reminder in
                    summary(of: reminder, due: reminder.dueDateComponents.flatMap { calendar.date(from: $0) }, timing: nil,
                            completed: reminder.completionDate.map { formatter.string(from: $0) }, describers: describers)
                })
            }
        }
    }

    public struct AddReminderResult {
        public var success: Bool
        public var error: String?
    }

    // dueDateComponents, when provided, should carry at least year/month/day
    // (and hour/minute if a time was given) — LocalToolServer builds this
    // from the tool's plain "date"/"time" string arguments before calling in.
    public static func addReminder(title: String, dueDateComponents: DateComponents?) -> AddReminderResult {
        guard let calendar = store.defaultCalendarForNewReminders() else {
            return AddReminderResult(success: false, error: "No default Reminders list is available to add to.")
        }
        let reminder = EKReminder(eventStore: store)
        reminder.title = title
        reminder.calendar = calendar
        reminder.dueDateComponents = dueDateComponents
        // DateComponents.date only resolves if the components carry their
        // own .calendar — ours don't (LocalToolServer builds them as plain
        // year/month/day/hour/minute), so that property is always nil here.
        // Resolve explicitly via Calendar.current.date(from:) instead; using
        // the .date fallback silently pinned every alarm (and the due date
        // Reminders.app then surfaced) to "right now" regardless of what was
        // actually requested.
        if let alarmDate = alarmDate(for: dueDateComponents) {
            // Without an alarm, Reminders won't surface the due time as a
            // notification — matches what the Reminders app itself does when
            // you set a due date/time on a new reminder.
            reminder.addAlarm(EKAlarm(absoluteDate: alarmDate))
        }
        do {
            try store.save(reminder, commit: true)
            return AddReminderResult(success: true, error: nil)
        } catch {
            return AddReminderResult(success: false, error: error.localizedDescription)
        }
    }

    public struct MutateReminderResult {
        public var success: Bool
        public var error: String?
        // Something the caller should pass on even though the change applied
        // (e.g. a due date that was filled in because the reminder had none).
        public var note: String?

        public init(success: Bool, error: String? = nil, note: String? = nil) {
            self.success = success
            self.error = error
            self.note = note
        }
    }

    /// The due dates of open reminders titled `title` (case-insensitive), nil for one with no due date:
    /// `addReminder` mentions an open reminder with the same title (Yet Another Chat, 2026-10-29: "make it due today"
    /// and "change the time to 2pm" each added one).
    public static func openReminders(titled title: String) async -> [String?] {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        return await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                let formatter = DateFormatter()
                formatter.dateStyle = .medium
                let matching = (reminders ?? []).filter {
                    ($0.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedTitle
                }
                continuation.resume(returning: matching.map { reminder in
                    guard let due = reminder.dueDateComponents, let date = Calendar.current.date(from: due) else { return nil }
                    formatter.timeStyle = due.hour == nil ? .none : .short
                    return formatter.string(from: date)
                })
            }
        }
    }

    // Sendable projection of just what the lookup below needs — EKReminder
    // itself isn't Sendable, so it can't cross the fetchReminders
    // completion-handler boundary directly; map to this first, then
    // re-resolve the one live EKReminder synchronously afterward (see
    // resolveOneReminder) once exactly one match is known.
    struct ReminderMatch: Sendable, Equatable {
        var calendarItemIdentifier: String
        var dueDateComponents: DateComponents?
        // What the user sees of it besides its title, to tell whether two matches differ at all (`pick`).
        var list: String = ""
        var isCompleted = false
        var notes: String?
        var priority = 0
    }

    // Which of a title's matches a change applies to, and what to say about it. Checking one off looks only at open
    // ones, reopening only at completed ones. Matches the user can't tell apart (same list, due date, state, notes and
    // priority: "milk" twice on the grocery list) aren't refused: one of them is changed, and the note says so. "Check
    // off one of the two milks" was refused, the model offering to clear both (grand run, 2026-11-03).
    static func pick(_ matches: [ReminderMatch], completing: Bool?) -> (match: ReminderMatch?, note: String?) {
        // In identifier order, so the same one is picked every time: the SDK's approval check resolves a change twice
        // and compares, and Reminders returns matches in no fixed order.
        var candidates = matches.sorted { $0.calendarItemIdentifier < $1.calendarItemIdentifier }
        if let completing, candidates.contains(where: { $0.isCompleted != completing }) {
            let narrowed = candidates.filter { $0.isCompleted != completing }
            if !narrowed.isEmpty { candidates = narrowed }
        }
        guard let first = candidates.first else { return (nil, nil) }
        if candidates.count == 1 { return (first, nil) }
        func same(_ a: ReminderMatch, _ b: ReminderMatch) -> Bool {
            a.dueDateComponents == b.dueDateComponents && a.list == b.list && a.isCompleted == b.isCompleted
                && (a.notes ?? "") == (b.notes ?? "") && a.priority == b.priority
        }
        guard candidates.allSatisfy({ same($0, first) }) else { return (nil, nil) }
        return (first, "there are \(candidates.count) identical reminders with this title; this changed one of them")
    }

    // Finds reminders with an exact (case-insensitive) title match,
    // optionally narrowed to a specific due day. Backs updateReminder/
    // deleteReminder's title(+due date)-based lookup below — see
    // CalendarAccess's resolveOneEvent doc comment for why title-based
    // lookup replaced identifier-based lookup; the same reasoning applies
    // here. Searches ALL reminders (not just the incomplete, due-dated ones
    // getUpcomingReminders shows), since a lookup should still find a
    // reminder the read listing wouldn't have surfaced in the first place
    // (e.g. one with no due date at all).
    private static func reminderMatches(title: String, dueOn day: Date?) async -> [ReminderMatch] {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let predicate = store.predicateForReminders(in: nil)
        let matches: [ReminderMatch] = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                let filtered = (reminders ?? []).filter {
                    ($0.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedTitle
                }
                let mapped = filtered.map {
                    ReminderMatch(calendarItemIdentifier: $0.calendarItemIdentifier, dueDateComponents: $0.dueDateComponents,
                                  list: $0.calendar?.calendarIdentifier ?? "", isCompleted: $0.isCompleted, notes: $0.notes,
                                  priority: $0.priority)
                }
                continuation.resume(returning: mapped)
            }
        }
        guard let day else { return matches }
        let calendar = Calendar.current
        return matches.filter {
            guard let due = $0.dueDateComponents, let dueDate = calendar.date(from: due) else { return false }
            return calendar.isDate(dueDate, inSameDayAs: day)
        }
    }

    struct LookupError: Error, Equatable { var message: String }

    // dueDate is optional, unlike CalendarAccess's onDate (events always
    // have a date; reminders may not) — if omitted, matches purely on
    // title across every reminder, which is fine as long as the title is
    // actually unique.
    static func resolveOneReminder(title: String, dueDate: DateComponents?, completing: Bool? = nil)
        async -> Result<(reminder: EKReminder, note: String?), LookupError> {
        let day = dueDate.flatMap { Calendar.current.date(from: $0) }
        let matches = await reminderMatches(title: title, dueOn: day)
        let dateQualifier = dueDate != nil ? " on that due date" : ""
        if matches.isEmpty {
            return .failure(LookupError(message: "No reminder titled \"\(title)\" found\(dateQualifier). Check getUpcomingReminders for the exact title\(dueDate != nil ? " and due date" : "")."))
        }
        let (picked, note) = pick(matches, completing: completing)
        guard let picked else {
            return .failure(LookupError(message: "Found \(matches.count) reminders titled \"\(title)\"\(dateQualifier) — can't tell which one you mean. Include the due date to narrow it down."))
        }
        guard let reminder = store.calendarItem(withIdentifier: picked.calendarItemIdentifier) as? EKReminder else {
            return .failure(LookupError(message: "The matching reminder could not be re-fetched — it may have just been deleted."))
        }
        return .success((reminder, note))
    }

    // Full Access only (see LocalToolServer.swift's dispatch, the real
    // enforcement point) — mutates an existing reminder, found by
    // title(+dueDate) (see resolveOneReminder above for why, not by
    // identifier). isCompleted is included (unlike CalendarAccess.updateEvent,
    // which has no equivalent concept) since "mark this reminder done" is
    // the single most common reminder edit.
    //
    // newDate/newTime are independently optional, each defaulting to the
    // *existing* reminder's own due-date component when omitted — same fix,
    // same reasoning, as CalendarAccess.updateEvent's newDate/newTime: a
    // caller changing only the due time (or only the due date) previously
    // had to resupply both, or the change silently didn't apply while still
    // reporting success.
    public static func updateReminder(title: String, dueDate: DateComponents?, newTitle: String?, newDate: DateComponents?, newTime: DateComponents?, isCompleted: Bool?) async -> MutateReminderResult {
        let reminder: EKReminder
        var notes: [String] = []
        switch await resolveOneReminder(title: title, dueDate: dueDate, completing: isCompleted) {
        case .success(let resolved):
            reminder = resolved.reminder
            if let note = resolved.note { notes.append(note) }
        case .failure(let error): return MutateReminderResult(success: false, error: error.message)
        }

        if let newTitle { reminder.title = newTitle }
        if newDate != nil || newTime != nil {
            switch mergedDueDate(existing: reminder.dueDateComponents, newDate: newDate, newTime: newTime) {
            case .failure(let error): return MutateReminderResult(success: false, error: error.message)
            case .success(let merged):
                let previous = reminder.dueDateComponents
                reminder.dueDateComponents = merged.components
                reminder.alarms = movedAlarms(reminder.alarms ?? [], from: previous, to: merged.components)
                if let note = merged.note { notes.append(note) }
            }
        }
        if let isCompleted { reminder.isCompleted = isCompleted }
        do {
            try store.save(reminder, commit: true)
            return MutateReminderResult(success: true, error: nil, note: notes.isEmpty ? nil : notes.joined(separator: "; "))
        } catch {
            return MutateReminderResult(success: false, error: error.localizedDescription)
        }
    }

    // The alarm a new or moved due date gets: one at the due time, none for
    // a day-only due date (Reminders notifies those at the user's all-day
    // time). An alarm at the day's start rang at 12 AM, and the Reminders app
    // showed 12 AM as the reminder's time (ChatAgain, 2026-11-01).
    static func alarmDate(for due: DateComponents?, calendar: Calendar = .current) -> Date? {
        guard let due, due.hour != nil else { return nil }
        return calendar.date(from: due)
    }

    // The alarms after a due-date change. An absolute alarm at the old due
    // time, or at the start of its day (the one addReminder set on a day-only
    // reminder before 2026-11-01), is replaced by the new due date's alarm;
    // any other alarm the user set stays. Without this, "change it to 2pm"
    // moved the due date while the alarm, which the Reminders app shows,
    // stayed at 12 AM (ChatAgain, 2026-11-01).
    static func movedAlarms(_ alarms: [EKAlarm], from old: DateComponents?, to new: DateComponents,
                            calendar: Calendar = .current) -> [EKAlarm] {
        var ours: Set<Date> = []
        if let old, let year = old.year, let month = old.month, let day = old.day {
            if let dayStart = calendar.date(from: DateComponents(year: year, month: month, day: day)) { ours.insert(dayStart) }
            if let due = alarmDate(for: old, calendar: calendar) { ours.insert(due) }
        }
        var kept = alarms.filter { alarm in alarm.absoluteDate.map { !ours.contains($0) } ?? true }
        if let due = alarmDate(for: new, calendar: calendar), !kept.contains(where: { $0.absoluteDate == due }) {
            kept.append(EKAlarm(absoluteDate: due))
        }
        return kept
    }

    struct MergedDueDate: Equatable {
        var components: DateComponents
        var note: String?
    }

    // The due date an update leaves on the reminder: the existing one with
    // the new date and/or time laid over it. Pure, so it can be tested
    // without an EKReminder.
    //
    // EKReminder's dueDateComponents setter raises an Objective-C
    // exception (not a Swift error — the process aborts) when the
    // components don't name a day: Yet Another Chat crashed on 2026-10-29
    // when "update the reminder to today 2pm" became a newTime-only call on
    // a reminder that had no due date, so the merged components held only
    // hour and minute. A time on its own now means today, and the caller is
    // told so; anything that still doesn't resolve to a date is refused as
    // an error instead of being handed to EventKit.
    static func mergedDueDate(existing: DateComponents?, newDate: DateComponents?, newTime: DateComponents?,
                              today: Date = Date(), calendar: Calendar = .current) -> Result<MergedDueDate, LookupError> {
        var components = existing ?? DateComponents()
        var note: String?
        if let newDate {
            components.year = newDate.year
            components.month = newDate.month
            components.day = newDate.day
        } else if components.year == nil || components.month == nil || components.day == nil {
            // A time-only change on a reminder with no due date: there is no
            // day to keep, so the time goes on today.
            let todayComponents = calendar.dateComponents([.year, .month, .day], from: today)
            components.year = todayComponents.year
            components.month = todayComponents.month
            components.day = todayComponents.day
            note = "the reminder had no due date, so it is now due today"
        }
        if let newTime {
            components.hour = newTime.hour
            components.minute = newTime.minute
        }
        guard let year = components.year, let month = components.month, let day = components.day,
              calendar.date(from: DateComponents(year: year, month: month, day: day,
                                                 hour: components.hour, minute: components.minute)) != nil,
              (1...12).contains(month), (1...31).contains(day),
              (0...23).contains(components.hour ?? 0), (0...59).contains(components.minute ?? 0) else {
            return .failure(LookupError(message: "the new due date/time is not a valid date"))
        }
        return .success(MergedDueDate(components: components, note: note))
    }

    public static func deleteReminder(title: String, dueDate: DateComponents?) async -> MutateReminderResult {
        let reminder: EKReminder
        let note: String?
        switch await resolveOneReminder(title: title, dueDate: dueDate) {
        case .success(let resolved): (reminder, note) = resolved
        case .failure(let error): return MutateReminderResult(success: false, error: error.message)
        }
        do {
            try store.remove(reminder, commit: true)
            return MutateReminderResult(success: true, error: nil, note: note)
        } catch {
            return MutateReminderResult(success: false, error: error.localizedDescription)
        }
    }
}

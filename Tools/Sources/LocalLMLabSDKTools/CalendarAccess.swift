import AppKit
import EventKit
import Foundation
import LocalLMLabSDKCore

// Calendar is the first permission-gated connector (Phase 3, see
// docs/requirements-connectors.md's roadmap). Unlike Filesystem's
// NSOpenPanel grant, EventKit access is a yes/no TCC grant tied to this
// app's bundle identity (ai.thisbrain.locallmlab.chooser) — there's no path
// to persist, just an authorization status the OS remembers on its own.
@available(macOS 26.0, *)
enum CalendarAccess {
    /// The SDK's shared store: asking for access, and replacing the store after a grant, are
    /// `SystemPermissions`'s, never this package's.
    static var store: EKEventStore { SystemPermissions.calendarStore }

    public static var authorizationStatus: EKAuthorizationStatus {
        EKEventStore.authorizationStatus(for: .event)
    }

    public static var isAuthorized: Bool {
        authorizationStatus == .fullAccess
    }




    public struct EventSummary: Codable {
        // EKEvent.eventIdentifier — kept here for any SDK consumer that
        // wants it directly, but NOT what updateEvent/deleteEvent below use
        // to find an event (they resolve by title+date instead — see
        // resolveOneEvent's doc comment for why this identifier turned out
        // to be a poor fit for a model-facing lookup key).
        public var eventIdentifier: String
        public var title: String
        public var start: String
        public var end: String
        public var calendar: String
        public var location: String?
        public var isAllDay: Bool
    }

    // Synchronous — EKEventStore's event-fetching APIs (as opposed to the
    // access-request APIs) are not async, so LocalToolServer's handler
    // doesn't need to bridge into Swift concurrency for this part.
    public static func upcomingEvents(days: Int) -> [EventSummary] {
        let clampedDays = max(1, min(days, 30))
        let start = Date()
        guard let end = Calendar.current.date(byAdding: .day, value: clampedDays, to: start) else {
            return []
        }
        return events(from: start, to: end)
    }

    /// Every event overlapping `start`…`end`, in every calendar, earliest first. EventKit answers at most four years per
    /// query; callers keep to less.
    public static func events(from start: Date, to end: Date) -> [EventSummary] {
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let events = store.events(matching: predicate).sorted { $0.startDate < $1.startDate }

        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        let day = DateFormatter()
        day.dateStyle = .medium
        day.timeStyle = .none

        return events.map { event in
            EventSummary(
                eventIdentifier: event.eventIdentifier,
                title: event.title ?? "(untitled)",
                // An all-day event's start is its day: "all day" alone left the model listing holidays with no dates.
                start: event.isAllDay ? day.string(from: event.startDate) : formatter.string(from: event.startDate),
                end: formatter.string(from: event.endDate),
                calendar: event.calendar.title,
                location: event.location,
                isAllDay: event.isAllDay
            )
        }
    }

    public struct AddEventResult {
        public var success: Bool
        public var error: String?
    }

    // No invitees/attendees are ever set — this is strictly a quick,
    // solo-event creator (e.g. "Movie at 7pm on Friday"), matching what was
    // asked for. EventKit would let a caller add EKParticipant/attendees via
    // a scheduled event, but nothing here exposes that.
    public static func addEvent(title: String, start: Date, end: Date) -> AddEventResult {
        guard let calendar = store.defaultCalendarForNewEvents else {
            return AddEventResult(success: false, error: "No default calendar is available to add to.")
        }
        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = start
        event.endDate = end
        event.calendar = calendar
        do {
            try store.save(event, span: .thisEvent, commit: true)
            return AddEventResult(success: true, error: nil)
        } catch {
            return AddEventResult(success: false, error: error.localizedDescription)
        }
    }

    public struct MutateEventResult {
        public var success: Bool
        public var error: String?
    }

    // Finds events with an exact (case-insensitive) title match, starting
    // on the given calendar day. Backs updateEvent/deleteEvent's
    // title+date-based lookup below — deliberately not by
    // EKEvent.eventIdentifier, per a real, twofold, observed problem with
    // identifier-based lookup: some calendar backends (Exchange/
    // Outlook-synced calendars in particular) hand back identifiers long
    // enough that listing them for every event in a week blew the
    // on-device model's context window on nothing more than a plain read;
    // and separately, the on-device model proved unreliable at faithfully
    // copying an opaque identifier string across two tool calls (observed
    // truncating/mangling one in practice). A human thinks in terms of "the
    // Birthday event on Aug 25," not a per-backend token — so does a small
    // on-device model, more reliably.
    private static func events(matchingTitle title: String, on day: Date) -> [EKEvent] {
        let calendar = Calendar.current
        guard let dayStart = calendar.date(bySettingHour: 0, minute: 0, second: 0, of: day),
              let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
            return []
        }
        let predicate = store.predicateForEvents(withStart: dayStart, end: dayEnd, calendars: nil)
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.events(matching: predicate).filter {
            ($0.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedTitle
        }
    }

    /// Whether an event titled `title` (case-insensitive) is already on the calendar on `day`: `addCalendarEvent`
    /// mentions it, since "move it to 2pm" with only the add tool at hand made a duplicate.
    public static func hasEvent(titled title: String, on day: Date) -> Bool {
        !events(matchingTitle: title, on: day).isEmpty
    }

    // Resolves title+onDate to exactly one event, or a clear, model-facing
    // error describing why it couldn't (none found, or more than one —
    // same-titled events on the same day are rare but real, e.g. two
    // separate "Lunch" entries).
    struct LookupError: Error { var message: String }

    /// `atTime` (hour and minute) picks among same-titled events on the day by their start: "cancel the 1:30 one" of
    /// two "Lunch" events was refused, and the error asked for a time no tool could pass.
    /// Internal, not private: the 3.1 option-group tools (CalendarEventTools) call it too.
    static func resolveOneEvent(title: String, onDate: DateComponents, atTime: DateComponents? = nil) -> Result<EKEvent, LookupError> {
        guard let day = Calendar.current.date(from: onDate) else {
            return .failure(LookupError(message: "Could not parse the given date."))
        }
        var matches = events(matchingTitle: title, on: day)
        if matches.isEmpty {
            return .failure(LookupError(message: "No event titled \"\(title)\" found on that date. Check getUpcomingEvents for the exact title and date."))
        }
        if let atTime {
            let starts = matches.map { Calendar.current.dateComponents([.hour, .minute], from: $0.startDate) }
            matches = zip(matches, starts).filter { $0.1.hour == atTime.hour && $0.1.minute == atTime.minute }.map(\.0)
            if matches.isEmpty {
                let times = starts.map { String(format: "%02d:%02d", $0.hour ?? 0, $0.minute ?? 0) }.joined(separator: ", ")
                return .failure(LookupError(message: "No event titled \"\(title)\" starts at that time on that date; it starts at \(times)."))
            }
        }
        if matches.count > 1 {
            return .failure(LookupError(message: "Found \(matches.count) events titled \"\(title)\" on that date. Pass currentTime (its start, HH:mm, as getUpcomingEvents shows it) to pick one."))
        }
        return .success(matches[0])
    }

    // Full Access only (see LocalToolServer.swift's dispatch, which is the
    // real enforcement point) — mutates an existing event, found by
    // title+onDate (see resolveOneEvent above for why, not by identifier).
    //
    // newDate/newTime are independently optional — each defaults to the
    // *existing* event's own date/time component when omitted, rather than
    // requiring both together. This matters: a caller asking to change only
    // the time (the common case — "move my 1pm to 3pm") previously had to
    // resupply the date too, or the update silently did nothing to
    // start/end at all while still reporting success. A real, observed
    // failure from the model: given no date at all, the old date+time-pair
    // requirement meant the "move to 3pm" request updated the event's
    // duration field but left start/end completely untouched, yet still
    // returned "Updated event ..." — a false success. Merging each
    // component against the event's current start (rather than requiring
    // the caller to restate the whole date/time) makes a partial update
    // both correct and actually a no-op-proof success/failure report.
    public static func updateEvent(title: String, onDate: DateComponents, atTime: DateComponents? = nil, newTitle: String?, newDate: DateComponents?, newTime: DateComponents?, durationMinutes: Int?) -> MutateEventResult {
        let event: EKEvent
        switch resolveOneEvent(title: title, onDate: onDate, atTime: atTime) {
        case .success(let resolved): event = resolved
        case .failure(let error): return MutateEventResult(success: false, error: error.message)
        }

        if let newTitle { event.title = newTitle }

        if newDate != nil || newTime != nil || durationMinutes != nil {
            let calendar = Calendar.current
            var startComponents = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: event.startDate)
            if let newDate {
                startComponents.year = newDate.year
                startComponents.month = newDate.month
                startComponents.day = newDate.day
            }
            if let newTime {
                startComponents.hour = newTime.hour
                startComponents.minute = newTime.minute
            }
            guard let newStart = calendar.date(from: startComponents) else {
                return MutateEventResult(success: false, error: "Could not compute the event's new start time.")
            }
            // A clock time skipped by a clock change ("02:30" the night clocks go forward) would move it an hour later.
            let landed = calendar.dateComponents([.hour, .minute], from: newStart)
            if landed.hour != startComponents.hour || landed.minute != startComponents.minute {
                return MutateEventResult(success: false, error: String(format: "%02d:%02d", startComponents.hour ?? 0, startComponents.minute ?? 0)
                    + " doesn't exist that day: the clocks change that night. Nothing was changed; ask the user which time they mean.")
            }
            let existingDurationMinutes = Int(event.endDate.timeIntervalSince(event.startDate) / 60)
            guard let newEnd = calendar.date(byAdding: .minute, value: durationMinutes ?? existingDurationMinutes, to: newStart) else {
                return MutateEventResult(success: false, error: "Could not compute the event's new end time.")
            }
            event.startDate = newStart
            event.endDate = newEnd
        }

        do {
            try store.save(event, span: .thisEvent, commit: true)
            return MutateEventResult(success: true, error: nil)
        } catch {
            return MutateEventResult(success: false, error: error.localizedDescription)
        }
    }

    public static func deleteEvent(title: String, onDate: DateComponents, atTime: DateComponents? = nil) -> MutateEventResult {
        let event: EKEvent
        switch resolveOneEvent(title: title, onDate: onDate, atTime: atTime) {
        case .success(let resolved): event = resolved
        case .failure(let error): return MutateEventResult(success: false, error: error.message)
        }
        do {
            try store.remove(event, span: .thisEvent, commit: true)
            return MutateEventResult(success: true, error: nil)
        } catch {
            return MutateEventResult(success: false, error: error.localizedDescription)
        }
    }
}

import EventKit
import Foundation
import LocalLMLabSDKCore
import FoundationModels

// The Calendar plug-in's tools, built from a runtime schema: the core arguments plus the option groups the
// conversation picked (`CalendarPlugin.optionGroups`), so a model sees a place argument only once the chat is about a
// place. The 3.0 tool types in CalendarTools.swift stay as they were. The core wording is theirs, tuned against real
// on-device failures: don't paraphrase it away (that file's comment says why).

/// Calendar's option groups, and the tools each adds arguments to.
enum CalendarGroups {
    static let place = "place", allDay = "allDay", calendar = "calendar", alerts = "alerts", repeats = "repeat"
    static let details = "details", timeZone = "timeZone"

    static let list = "getUpcomingEvents", add = "addCalendarEvent", update = "updateCalendarEvent"
    static let delete = "deleteCalendarEvent"

    /// `calendarNames` add a trigger each ("Family calendar"), past the capitalized-word one.
    static func all(calendarNames: [String]) -> [ToolOptionGroup] {
        let named = calendarNames.map { #"(?i)\b"# + NSRegularExpression.escapedPattern(for: $0) + #" calendar\b"# }
        return [
            ToolOptionGroup(id: place, tools: [add, update], triggers: [
                #"\bat (the )?[A-Z][a-z]"#, #"\d+ \w+ (Street|St|Avenue|Ave|Road|Rd|Blvd|Lane|Ln|Drive|Dr|Way)\b"#,
                #"(?i)\b(location|place|venue|address|where)\b"#, #"(?i)\binstead\b"#]),
            ToolOptionGroup(id: allDay, tools: [add, update], triggers: [
                #"(?i)\ball[- ]day\b"#, #"(?i)\b(block out|whole day|entire day|birthday|anniversary|vacation|holiday|days? off)\b"#,
                #"(?i)\b\d{1,2}(st|nd|rd|th)? ?(to|through|until|-|–) ?\d{1,2}(st|nd|rd|th)?\b(?! ?(am|pm|:))"#]),
            ToolOptionGroup(id: calendar, tools: [list, add, update], triggers: [
                #"\b[A-Z][a-z]+ calendar\b"#, #"(?i)\b(calendars|which calendar)\b"#] + named),
            ToolOptionGroup(id: alerts, tools: [add, update], triggers: [
                #"(?i)\b(alerts?|alarms?|notify|notification|remind me)\b"#,
                #"(?i)\b(\d+|an?|one|two|half an?) ?(minutes?|mins?|hours?|days?|weeks?) (before|ahead|early)\b"#]),
            ToolOptionGroup(id: repeats, tools: [add, update, delete], triggers: [
                #"(?i)\b(every|each|weekly|daily|monthly|yearly|annually|weekdays|repeat\w*|recurring|series)\b"#,
                #"(?i)\b(from now on|all future|future ones|after this week|later ones)\b"#]),
            ToolOptionGroup(id: details, tools: [add, update], triggers: [
                #"https?://"#, #"(?i)\b(link|url|notes?|zoom|video call)\b"#]),
            ToolOptionGroup(id: timeZone, tools: [add, update], triggers: [
                #"\b[A-Z][a-z]+ time\b"#, #"(?i)\btime ?zone\b"#,
                #"\b(PST|PDT|EST|EDT|CST|CDT|MST|MDT|GMT|UTC|BST|CET|CEST|JST|IST|AEST|AEDT)\b"#]),
        ]
    }

    static let repeatValues = ["daily", "weekly", "weekdays", "monthly", "monthlyOnWeekday", "yearly"]
}

/// A tool with a runtime schema (Calendar's, Reminders'); its arguments arrive as the generated content's JSON values.
struct GroupedTool: Tool, ImpactRatedTool, ToolStatusTextProviding, TargetResolvingTool {
    typealias Arguments = GeneratedContent
    let name: String
    let description: String
    let parameters: GenerationSchema
    let impact: ToolImpact
    var status: ToolStatusText? = nil
    /// The items a call would change, for the SDK's check that they're the ones the user approved.
    var resolve: (@Sendable (ToolArgumentValues) async -> [ToolTarget]?)? = nil
    let run: @Sendable (ToolArgumentValues) async -> String

    func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { status }

    func targets(for arguments: GeneratedContent) async -> [ToolTarget]? {
        await resolve?(ToolArgumentValues(values: MCPTool.convertToMCPArguments(arguments)))
    }

    func call(arguments: GeneratedContent) async throws -> String {
        await run(ToolArgumentValues(values: MCPTool.convertToMCPArguments(arguments)))
    }
}

/// The schema helpers a set of grouped tools shares (Calendar's, Reminders').
protocol GroupedToolSet {}

extension GroupedToolSet {
    func make(_ name: String, _ description: String, _ properties: [DynamicGenerationSchema.Property], impact: ToolImpact,
              run: @escaping @Sendable (ToolArgumentValues) async -> String) -> GroupedTool {
        make(name, description, properties, impact: impact, status: ToolStatusTexts.builtIn[name], run: run)
    }

    /// A change or delete, with the items it names resolved for the SDK's approval check.
    func make(_ name: String, _ description: String, _ properties: [DynamicGenerationSchema.Property], impact: ToolImpact,
              resolve: @escaping @Sendable (ToolArgumentValues) async -> [ToolTarget]?,
              run: @escaping @Sendable (ToolArgumentValues) async -> String) -> GroupedTool {
        var tool = make(name, description, properties, impact: impact, status: ToolStatusTexts.builtIn[name], run: run)
        tool.resolve = resolve
        return tool
    }

    func make(_ name: String, _ description: String, _ properties: [DynamicGenerationSchema.Property], impact: ToolImpact,
              status: ToolStatusText?, run: @escaping @Sendable (ToolArgumentValues) async -> String) -> GroupedTool {
        // No description on the root: the tool's own is sent already, and Apple's count showed it twice (1,636 tokens
        // for the core against 1,191 in 3.0).
        let schema = (try? GenerationSchema(root: DynamicGenerationSchema(name: name, properties: properties), dependencies: []))
            ?? (try! GenerationSchema(root: DynamicGenerationSchema(name: name, properties: []), dependencies: []))
        return GroupedTool(name: name, description: description, parameters: schema, impact: impact, status: status, run: run)
    }

    func string(_ name: String, _ description: String, optional: Bool = true) -> DynamicGenerationSchema.Property {
        .init(name: name, description: description, schema: DynamicGenerationSchema(type: String.self), isOptional: optional)
    }

    func int(_ name: String, _ description: String) -> DynamicGenerationSchema.Property {
        .init(name: name, description: description, schema: DynamicGenerationSchema(type: Int.self), isOptional: true)
    }

    func bool(_ name: String, _ description: String) -> DynamicGenerationSchema.Property {
        .init(name: name, description: description, schema: DynamicGenerationSchema(type: Bool.self), isOptional: true)
    }

    func choice(_ name: String, _ description: String, _ values: [String]) -> DynamicGenerationSchema.Property {
        .init(name: name, description: description, schema: DynamicGenerationSchema(name: name, anyOf: values), isOptional: true)
    }

    /// A name (a calendar's, a list's), or a list of them: one of `known` when there are any, any text otherwise.
    func names(_ name: String, _ description: String, _ known: [String], many: Bool) -> DynamicGenerationSchema.Property {
        var seen: Set<String> = []
        let unique = known.filter { !$0.isEmpty && seen.insert($0).inserted }
        let one = unique.isEmpty ? DynamicGenerationSchema(type: String.self)
            : DynamicGenerationSchema(name: name + "Name", anyOf: unique)
        return .init(name: name, description: description, schema: many ? DynamicGenerationSchema(arrayOf: one) : one, isOptional: true)
    }
}

/// The values a model sent to one tool call, read leniently: an empty string is "not given", as the 3.0
/// tools treat it. On a change, `change(_:)` says whether to keep, remove or set a value; the SDK writes "an empty
/// string removes it" into the argument's description, so what the model sends and what an option reads agree.
public struct ToolArgumentValues: Sendable {
    let values: [String: MCPValue]

    init(values: [String: MCPValue]) {
        self.values = values
    }

    /// On a change: `.keep` when the argument wasn't sent, `.remove` for an empty one, `.set` otherwise.
    public func change(_ name: String) -> OptionChange<String> {
        guard let text = raw(name) else { return .keep }
        return text.isEmpty ? .remove : .set(text)
    }

    /// On a change, for a list: `.keep` when it wasn't sent, `.remove` for an empty list, `.set` otherwise.
    public func changeList(_ name: String) -> OptionChange<[String]> {
        guard values[name] != nil else { return .keep }
        let items = strings(name) ?? []
        return items.isEmpty ? .remove : .set(items)
    }

    public func string(_ name: String) -> String? {
        raw(name).flatMap { $0.isEmpty ? nil : $0 }
    }

    func raw(_ name: String) -> String? {
        if case .string(let text)? = values[name] { return text.trimmingCharacters(in: .whitespacesAndNewlines) }
        return nil
    }

    public func int(_ name: String) -> Int? {
        switch values[name] {
        case .number(let number)?: return Self.whole(number)
        case .string(let text)?: return Int(text.trimmingCharacters(in: .whitespaces))
        default: return nil
        }
    }

    /// Clamped far past any range a tool takes, so a huge number is refused by that range check, not a crash.
    static func whole(_ number: Double) -> Int? {
        number.isFinite ? Int(min(max(number, -1e15), 1e15)) : nil
    }

    public func bool(_ name: String) -> Bool? {
        switch values[name] {
        case .bool(let flag)?: return flag
        case .string(let text)?: return ["true": true, "false": false][text.lowercased()]
        default: return nil
        }
    }

    public func ints(_ name: String) -> [Int]? {
        guard case .array(let items)? = values[name] else { return int(name).map { [$0] } }
        return items.compactMap { item -> Int? in
            if case .number(let number) = item { return Self.whole(number) }
            if case .string(let text) = item { return Int(text) }
            return nil
        }
    }

    public func strings(_ name: String) -> [String]? {
        guard case .array(let items)? = values[name] else { return string(name).map { [$0] } }
        return items.compactMap { item -> String? in
            if case .string(let text) = item, !text.isEmpty { return text }
            return nil
        }
    }
}

/// The four Calendar tools for one set of option groups.
struct CalendarEventTools: GroupedToolSet {
    let groups: Set<String>
    /// Ours removed, and a developer's added.
    let options: CalendarOptions
    /// Calendars that can take new events, and every event calendar: offered by name when Calendar access is granted,
    /// so the model picks one that exists. Empty: any name, checked when the tool runs.
    let writableCalendars: [String]
    let allCalendars: [String]

    init(groups: Set<String>, options: CalendarOptions = .standard, writableCalendars: [String]? = nil, allCalendars: [String]? = nil) {
        self.groups = groups
        self.options = options
        let granted = CalendarAccess.isAuthorized
        self.writableCalendars = writableCalendars ?? (granted ? CalendarEdits.calendars(writable: true).map(\.title) : [])
        self.allCalendars = allCalendars ?? (granted ? CalendarEdits.calendars(writable: false).map(\.title) : [])
    }

    private func has(_ group: String) -> Bool {
        groups.contains(group) && !options.removed.contains { $0.rawValue == group }
    }

    /// Whether the tool can set what `group` sets: ours is in, or a developer's option in the conversation covers it.
    private func can(_ group: String) -> Bool {
        has(group) || options.added.contains { groups.contains($0.id) && $0.covers.contains { $0.rawValue == group } }
    }

    /// A developer's options in the conversation for `tool`.
    private func extras(_ tool: CalendarOption.Tool) -> [CalendarOption] {
        options.added.filter { groups.contains($0.id) && $0.tools.contains(tool) }
    }

    /// Every developer option in the conversation, for the listing's line.
    private var describers: [CalendarOption] { options.added.filter { groups.contains($0.id) } }

    private func impact(_ base: ToolImpact, _ tool: CalendarOption.Tool) -> ToolImpact {
        extras(tool).compactMap(\.impact).reduce(base) { max($0, $1) }
    }

    func tools() -> [any Tool] { [list(), add(), update(), delete()] }

    // MARK: getUpcomingEvents

    func list() -> GroupedTool {
        var properties: [DynamicGenerationSchema.Property] = [
            int("days", "How many days to look through. Defaults to 7 if omitted, or 366 when text is given; at most 366."),
            string("from", "The first day to look from, in yyyy-MM-dd format, e.g. \"2026-07-24\"; it may be in the past, for events already over. Omit to start now."),
            string("text", "Only events whose title, place or notes contain this, e.g. \"dentist\". Omit for every event."),
        ]
        if has(CalendarGroups.calendar) {
            properties.append(names("calendars", "Only events in these calendars. Omit for every calendar.", allCalendars, many: true))
        }
        // "Which calendars do I have?": the listing ends with every calendar's name once the group is in.
        let description = GetUpcomingEventsTool.defaultDescription
            + (has(CalendarGroups.calendar) ? " It ends with the names of all the user's calendars, empty ones too." : "")
        let groups = groups, describers = describers
        return make(CalendarGroups.list, description, properties, impact: .read) { args in
            CalendarEdits.list(args, groups: groups, describers: describers)
        }
    }

    // MARK: addCalendarEvent

    func add() -> GroupedTool {
        let allDay = has(CalendarGroups.allDay)
        var properties: [DynamicGenerationSchema.Property] = [
            string("title", "The event's title, e.g. \"Movie\".", optional: false),
            string("date", "Event date in yyyy-MM-dd format, e.g. \"2026-07-24\".", optional: false),
            string("time", "Event start time in 24-hour HH:mm format, e.g. \"19:00\" for 7pm." + (allDay ? " Omit for an all-day event." : ""),
                   optional: allDay),
            int("durationMinutes", "Event duration in minutes. Defaults to 60 if omitted."),
        ]
        properties += optionProperties(update: false)
        properties += extras(.add).flatMap { $0.arguments.map { $0.property(change: false) } }
        var description = "Creates a quick Calendar event with a title, date, time, and duration. No invitees are added — "
            + "solo events only. To move or change an existing event, use updateCalendarEvent instead. Requires Calendar "
            + "access to have been granted first."
        var cant: [String] = []
        if !can(CalendarGroups.place) { cant.append("a place") }
        if !can(CalendarGroups.details) { cant.append("notes or a link") }
        if !can(CalendarGroups.alerts) { cant.append("alerts") }
        if !can(CalendarGroups.repeats) { cant.append("a repeat") }
        if !can(CalendarGroups.allDay) { cant.append("an all-day event") }
        if !can(CalendarGroups.timeZone) { cant.append("another time zone") }
        let otherCalendar = can(CalendarGroups.calendar) ? nil : "add to a calendar other than the default"
        if let sentence = Self.cantSentence("set", cant, otherCalendar) {
            description += " " + sentence + ": if the user asks for one of these, create the event without it and say plainly what wasn't set."
        }
        let groups = groups, extras = extras(.add), describers = describers
        return make(CalendarGroups.add, description, properties, impact: impact(.mutate, .add)) { args in
            CalendarEdits.add(args, groups: groups, extras: extras, describers: describers)
        }
    }

    // MARK: updateCalendarEvent

    func update() -> GroupedTool {
        var properties: [DynamicGenerationSchema.Property] = [
            string("title", "The exact title of the existing event to modify, exactly as shown by getUpcomingEvents.", optional: false),
            string("currentDate", "The event's CURRENT date, yyyy-MM-dd, as getUpcomingEvents shows it. It only finds the event: a new date goes in newDate.", optional: false),
            string("currentTime", "The event's CURRENT start time, HH:mm, as getUpcomingEvents shows it. Only needed when two events with this title are on that date; omit otherwise."),
            string("newTitle", "New title. Omit to leave the title unchanged."),
            string("newDate", "The date to move it to, yyyy-MM-dd (\"move it to tomorrow\"). Omit to keep its date."),
            string("newTime", "The start time to move it to, 24-hour HH:mm: \"15:00\" for \"3pm\". Never its current time. Omit to keep its time."),
            int("durationMinutes", "New event duration in minutes. Omit to keep the event's current duration."),
        ]
        properties += optionProperties(update: true)
        properties += extras(.update).flatMap { $0.arguments.map { $0.property(change: true) } }
        // The first sentence names what the groups add: with only "title and/or date/time/duration" there, "Add a 30
        // minute alert to the design review" made a second event (on-device, 2026-11-02).
        var changes = ["title", "date/time/duration"]
        if has(CalendarGroups.place) { changes.append("place") }
        if has(CalendarGroups.allDay) { changes.append("all-day") }
        if has(CalendarGroups.calendar) { changes.append("calendar") }
        if has(CalendarGroups.alerts) { changes.append("alerts") }
        if has(CalendarGroups.repeats) { changes.append("repeat") }
        if has(CalendarGroups.details) { changes.append("notes, link") }
        if has(CalendarGroups.timeZone) { changes.append("time zone") }
        let what = changes.count == 2 ? "title and/or date/time/duration" : changes.dropLast().joined(separator: ", ") + " and/or " + changes.last!
        // Shorter than 3.0's: the same rules, fewer tokens; the request sets showed no new misses.
        var description = "Modifies an existing Calendar event — \(what). Find it by its exact title and current date "
            + "from getUpcomingEvents. Give only what changes; the rest is kept."
        var cant: [String] = []
        if !can(CalendarGroups.place) { cant.append("a place") }
        if !can(CalendarGroups.details) { cant.append("notes or a link") }
        if !can(CalendarGroups.alerts) { cant.append("alerts") }
        if !can(CalendarGroups.repeats) { cant.append("the repeat") }
        if !can(CalendarGroups.calendar) { cant.append("the calendar") }
        if !can(CalendarGroups.allDay) { cant.append("whether it's all day") }
        if !can(CalendarGroups.timeZone) { cant.append("its time zone") }
        let onlyOne = can(CalendarGroups.repeats) ? nil : "for a repeating event it changes only the one on currentDate"
        if let sentence = Self.cantSentence("change", cant, onlyOne, joiner: ", and ") {
            description += " " + sentence + ": say so plainly if the user asks for more."
        }
        let groups = groups, extras = extras(.update), describers = describers
        return make(CalendarGroups.update, description, properties, impact: impact(.mutate, .update), resolve: CalendarEdits.target) { args in
            CalendarEdits.update(args, groups: groups, extras: extras, describers: describers)
        }
    }

    // MARK: deleteCalendarEvent

    func delete() -> GroupedTool {
        var properties: [DynamicGenerationSchema.Property] = [
            string("title", "The exact title of the event to delete, exactly as shown by getUpcomingEvents.", optional: false),
            string("currentDate", "The event's current date, in yyyy-MM-dd format, exactly as shown by getUpcomingEvents.", optional: false),
            string("currentTime", "The event's CURRENT start time, HH:mm, as getUpcomingEvents shows it. Only needed when two events with this title are on that date; omit otherwise."),
        ]
        var description = "Permanently deletes an existing Calendar event. Identify it by its exact title and date, both as "
            + "shown by getUpcomingEvents. This cannot be undone."
        if has(CalendarGroups.repeats) {
            properties.append(applyTo("For a repeating event: thisEvent for just this one, or futureEvents for it and every later one. If the user didn't say, ask them."))
            description += " For a repeating event, applyTo says whether later ones go too."
        } else {
            description += " For a repeating event it deletes only the one on that date."
        }
        let groups = groups
        return make(CalendarGroups.delete, description, properties, impact: .destructive, resolve: CalendarEdits.target) { args in
            CalendarEdits.delete(args, groups: groups)
        }
    }

    // MARK: the option groups' arguments

    private func optionProperties(update: Bool) -> [DynamicGenerationSchema.Property] {
        var properties: [DynamicGenerationSchema.Property] = []
        if has(CalendarGroups.allDay) {
            properties.append(bool("allDay", update
                ? "True to make it all day; false to give it a time again, with newTime."
                : "True for an all-day event; time is then left out."))
            properties.append(string("lastDay", "For several days, e.g. \"the 20th to the 22nd\": the last day, yyyy-MM-dd. One event covers them all."))
        }
        if has(CalendarGroups.place) {
            properties.append(string("location", update
                ? "Where it is from now on, e.g. \"Zuni Café, San Francisco\". An empty string removes the place."
                : "Where it is, e.g. \"Zuni Café, San Francisco\"."))
        }
        if has(CalendarGroups.calendar) {
            properties.append(names("calendar", update ? "The calendar to move it to." : "Which calendar to add it to. Omit for the default.",
                                    writableCalendars, many: false))
        }
        if has(CalendarGroups.alerts) {
            properties.append(.init(name: "alertMinutesBefore", description: update
                ? "Its alerts from now on, in minutes before the start, e.g. [15]; [] removes them. Omit to keep them."
                : "Alerts, in minutes before the start, e.g. [15] or [1440, 60].",
                schema: DynamicGenerationSchema(arrayOf: DynamicGenerationSchema(type: Int.self)), isOptional: true))
        }
        if has(CalendarGroups.repeats) {
            let values = CalendarGroups.repeatValues + (update ? ["none"] : [])
            properties.append(.init(name: "repeat", description: "How often it repeats" + (update ? " from now on" : "")
                + "; monthlyOnWeekday is e.g. every first Thursday."
                + (update ? " none ends the series at currentDate; to keep it up to a day, give repeatUntil instead. Omit to keep it."
                          : " Omit for a one-time event."),
                schema: DynamicGenerationSchema(name: "repeat", anyOf: values), isOptional: true))
            properties.append(int("repeatEvery", "Repeats every N days, weeks, months or years, e.g. 2. Defaults to 1."))
            properties.append(string("repeatUntil", update
                ? "The last day it repeats, yyyy-MM-dd. Alone, it ends a repeating event after that day and keeps the rest."
                : "The last day it repeats, yyyy-MM-dd. Omit for no end."))
            if update {
                properties.append(applyTo("For a repeating event: thisEvent for just this one, or futureEvents for it and every later one (\"from now on\"). If the user didn't say, ask them."))
            }
        }
        if has(CalendarGroups.details) {
            properties.append(string("notes", update ? "Its notes, replacing any there. An empty string removes them." : "Notes on the event."))
            properties.append(string("url", update ? "A link, such as a video call; an empty string removes it." : "A link, such as a video call."))
        }
        if has(CalendarGroups.timeZone) {
            properties.append(string("timeZone", update
                ? "The time zone newDate and newTime are in, which the event keeps, e.g. \"Asia/Tokyo\". Omit for the event's own."
                : "The time zone date and time are in, e.g. \"Asia/Tokyo\" for \"9am Tokyo time\". Omit for this Mac's."))
        }
        return properties
    }

    /// "It can't set a place, alerts or a repeat, or add to a calendar other than the default", from what's left out;
    /// nil when nothing is.
    static func cantSentence(_ verb: String, _ items: [String], _ extra: String?, joiner: String = ", or ") -> String? {
        let listed: String?
        switch items.count {
        case 0: listed = nil
        case 1: listed = "It can't \(verb) \(items[0])"
        default: listed = "It can't \(verb) " + items.dropLast().joined(separator: ", ") + " or " + items.last!
        }
        switch (listed, extra) {
        case (nil, nil): return nil
        case (let listed?, nil): return listed
        case (nil, let extra?): return verb == "set" ? "It can't \(extra)" : extra.prefix(1).uppercased() + extra.dropFirst()
        case (let listed?, let extra?): return listed + joiner + extra
        }
    }

    private func applyTo(_ description: String) -> DynamicGenerationSchema.Property {
        .init(name: "applyTo", description: description,
              schema: DynamicGenerationSchema(name: "applyTo", anyOf: ["thisEvent", "futureEvents"]), isOptional: true)
    }
}

// MARK: - EventKit

/// What the Calendar tools do to EventKit. Every argument is checked before anything is saved, so a bad one changes
/// nothing and comes back to the model as an error it can act on.
enum CalendarEdits {
    static var store: EKEventStore { CalendarAccess.store }

    static func calendars(writable: Bool) -> [EKCalendar] {
        store.calendars(for: .event).filter { !writable || $0.allowsContentModifications }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    struct Failure: Error { let message: String }

    // MARK: list

    static func list(_ args: ToolArgumentValues, groups: Set<String>, describers: [CalendarOption] = []) -> String {
        let text = args.string("text")
        let window: SearchWindow
        switch SearchWindow.make(from: args.string("from"), days: args.int("days") ?? (text == nil ? nil : SearchWindow.maxDays)) {
        case .success(let made): window = made
        case .failure(let error): return error.message
        }
        var only: [EKCalendar]?
        if groups.contains(CalendarGroups.calendar), let names = args.strings("calendars"), !names.isEmpty {
            switch calendars(named: names, writable: false) {
            case .success(let found): only = found
            case .failure(let error): return error.message
            }
        }
        let predicate = store.predicateForEvents(withStart: window.start, end: window.end, calendars: only)
        var events = store.events(matching: predicate).sorted { $0.startDate < $1.startDate }
        if let text {
            events = events.filter { event in
                [event.title, event.location, event.notes].contains { $0?.localizedCaseInsensitiveContains(text) == true }
            }
        }
        let matching = text.map { " matching \"\($0)\"" } ?? ""
        let names = groups.contains(CalendarGroups.calendar)
            ? "\nYour calendars: " + calendars(writable: false).map(\.title).joined(separator: ", ") : ""
        guard !events.isEmpty else { return "No events\(matching) found \(window.label)." + window.note + names }
        let lines = events.prefix(SearchWindow.maxListed).map { line($0, groups: groups, describers: describers) }
        return lines.joined(separator: "\n") + SearchWindow.more(events.count) + window.note + names
    }

    /// One event as the listing shows it: the 3.0 line, plus what the conversation's groups can change, so the model
    /// can check its work.
    static func line(_ event: EKEvent, groups: Set<String>, describers: [CalendarOption] = []) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        if let zone = event.timeZone, !event.isAllDay, groups.contains(CalendarGroups.timeZone) { formatter.timeZone = zone }
        let when = event.isAllDay ? "all day" : "\(formatter.string(from: event.startDate)) to \(formatter.string(from: event.endDate))"
        var line = "\(event.title ?? "(untitled)") — \(when) (\(event.calendar?.title ?? ""))"
        if let location = event.location, !location.isEmpty { line += " @ \(location)" }
        var more: [String] = []
        if groups.contains(CalendarGroups.allDay), event.isAllDay {
            let day = DateFormatter()
            day.dateFormat = "yyyy-MM-dd"
            let first: Date = event.startDate, end: Date = event.endDate
            let last = Calendar.current.date(byAdding: .second, value: -1, to: end) ?? end
            more.append(Calendar.current.isDate(first, inSameDayAs: last)
                ? "on \(day.string(from: first))" : "from \(day.string(from: first)) to \(day.string(from: last))")
        }
        if groups.contains(CalendarGroups.timeZone), let zone = event.timeZone, !event.isAllDay, zone.identifier != TimeZone.current.identifier {
            more.append("time zone \(zone.identifier)")
        }
        if groups.contains(CalendarGroups.repeats), let rule = event.recurrenceRules?.first { more.append(describe(rule)) }
        if groups.contains(CalendarGroups.alerts), let alarms = event.alarms, !alarms.isEmpty {
            let minutes = alarms.compactMap { $0.absoluteDate == nil ? Int(-$0.relativeOffset / 60) : nil }
            if !minutes.isEmpty { more.append("alerts " + minutes.map { "\($0) min" }.joined(separator: ", ") + " before") }
        }
        if groups.contains(CalendarGroups.details) {
            if let url = event.url { more.append("link \(url.absoluteString)") }
            if let notes = event.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
                let flat = notes.replacingOccurrences(of: "\n", with: " ")
                more.append("notes \"" + (flat.count > 120 ? flat.prefix(120) + "…" : flat) + "\"")
            }
        }
        more += describers.compactMap { $0.describe?(event) }
        return more.isEmpty ? line : line + " [" + more.joined(separator: "; ") + "]"
    }

    /// A developer's options' `apply`, in order, before the save: an error stops it, and its message is
    /// the tool's.
    static func applyExtras(_ extras: [CalendarOption], _ args: ToolArgumentValues, to event: EKEvent) -> String? {
        for option in extras {
            do { try option.apply?(args, event) } catch let error as OptionError {
                return "Error: \(error.message)"
            } catch {
                return "Error: \(option.id): \(error.localizedDescription)"
            }
        }
        return nil
    }

    static func describe(_ rule: EKRecurrenceRule) -> String {
        let unit: String
        switch rule.frequency {
        case .daily: unit = "day"
        case .weekly: unit = "week"
        case .monthly: unit = "month"
        case .yearly: unit = "year"
        @unknown default: unit = "time"
        }
        var text = rule.interval > 1 ? "repeats every \(rule.interval) \(unit)s" : "repeats every \(unit)"
        if rule.frequency == .weekly, let days = rule.daysOfTheWeek, Set(days.map(\.dayOfTheWeek.rawValue)) == Set(2...6) {
            text = "repeats on weekdays"
        } else if rule.frequency == .monthly, let day = rule.daysOfTheWeek?.first, day.weekNumber != 0 {
            let names = Calendar.current.weekdaySymbols
            let ordinal = day.weekNumber == -1 ? "last" : ["first", "second", "third", "fourth", "fifth"][min(max(day.weekNumber, 1), 5) - 1]
            text += " on the \(ordinal) \(names[day.dayOfTheWeek.rawValue - 1])"
        }
        if let end = rule.recurrenceEnd?.endDate {
            let day = DateFormatter()
            day.dateFormat = "yyyy-MM-dd"
            text += " until \(day.string(from: end))"
        }
        return text
    }

    // MARK: the options, checked

    /// The option groups' values a call sent, each checked; only the groups the tool has are read.
    struct Options {
        var allDay: Bool?
        var lastDay: DateComponents?
        var location: String?
        var calendar: EKCalendar?
        var alerts: [Int]?
        var repeats: String?
        var repeatEvery = 1
        var repeatEveryGiven = false
        var repeatUntil: DateComponents?
        var notes: String?
        var url: String?
        var timeZone: TimeZone?
        var span: EKSpan = .thisEvent
    }

    static func options(_ args: ToolArgumentValues, groups: Set<String>, update: Bool) -> Result<Options, Failure> {
        var options = Options()
        if groups.contains(CalendarGroups.allDay) {
            options.allDay = args.bool("allDay")
            if let last = args.string("lastDay") {
                guard let parsed = parseDateComponents(last) else { return .failure(Failure(message: "Error: could not parse lastDay. Use \"yyyy-MM-dd\".")) }
                options.lastDay = parsed
            }
        }
        if groups.contains(CalendarGroups.place) { options.location = update ? args.raw("location") : args.string("location") }
        if groups.contains(CalendarGroups.calendar), let name = args.string("calendar") {
            switch calendars(named: [name], writable: true) {
            case .success(let found): options.calendar = found.first
            case .failure(let error): return .failure(error)
            }
        }
        if groups.contains(CalendarGroups.alerts), let minutes = args.ints("alertMinutesBefore") {
            guard minutes.count <= 10, minutes.allSatisfy({ (0...40_320).contains($0) }) else {
                return .failure(Failure(message: "Error: alertMinutesBefore takes at most 10 alerts, each 0 to 40,320 minutes (four weeks) before the start."))
            }
            options.alerts = minutes
        }
        if groups.contains(CalendarGroups.repeats) {
            if let value = args.string("repeat") {
                guard CalendarGroups.repeatValues.contains(value) || (update && value == "none") else {
                    return .failure(Failure(message: "Error: repeat must be one of " + CalendarGroups.repeatValues.joined(separator: ", ") + (update ? " or none." : ".")))
                }
                options.repeats = value
            }
            if let every = args.int("repeatEvery") {
                guard (1...99).contains(every) else { return .failure(Failure(message: "Error: repeatEvery must be between 1 and 99.")) }
                options.repeatEvery = every
                options.repeatEveryGiven = true
            }
            if let until = args.string("repeatUntil") {
                guard let parsed = parseDateComponents(until) else { return .failure(Failure(message: "Error: could not parse repeatUntil. Use \"yyyy-MM-dd\".")) }
                options.repeatUntil = parsed
            }
            if (options.repeatUntil != nil || args.int("repeatEvery") != nil), options.repeats == nil, !update {
                return .failure(Failure(message: "Error: repeatEvery and repeatUntil need repeat, e.g. \"weekly\"."))
            }
            options.span = args.string("applyTo") == "futureEvents" ? .futureEvents : .thisEvent
        }
        if groups.contains(CalendarGroups.details) {
            options.notes = update ? args.raw("notes") : args.string("notes")
            if let url = update ? args.raw("url") : args.string("url") {
                guard url.isEmpty || (URL(string: url)?.scheme?.isEmpty == false) else {
                    return .failure(Failure(message: "Error: url must be a full link, such as \"https://meet.example.com/abc\"."))
                }
                options.url = url
            }
        }
        if groups.contains(CalendarGroups.timeZone), let name = args.string("timeZone") {
            guard let zone = TimeZone(identifier: name) ?? TimeZone(abbreviation: name.uppercased()) else {
                return .failure(Failure(message: "Error: unknown time zone \"\(name)\". Use a name such as \"Asia/Tokyo\" or \"America/New_York\"."))
            }
            options.timeZone = zone
        }
        return .success(options)
    }

    /// Calendars by the names a model gave, case-insensitive; an unknown name is an error listing the real ones.
    static func calendars(named names: [String], writable: Bool) -> Result<[EKCalendar], Failure> {
        let all = calendars(writable: writable)
        var found: [EKCalendar] = []
        for name in names {
            let wanted = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let calendar = all.first(where: { $0.title.caseInsensitiveCompare(wanted) == .orderedSame }) else {
                let known = all.map { "\"\($0.title)\"" }.joined(separator: ", ")
                return .failure(Failure(message: "Error: no calendar named \"\(wanted)\"" + (writable ? " that can take events" : "")
                    + (known.isEmpty ? "." : ". The calendars are: \(known).")))
            }
            found.append(calendar)
        }
        return .success(found)
    }

    /// The rule for `options.repeats` from `start`; nil for none.
    static func rule(_ options: Options, start: Date, calendar: Calendar) -> EKRecurrenceRule? {
        guard let value = options.repeats, value != "none" else { return nil }
        let frequency: EKRecurrenceFrequency
        var days: [EKRecurrenceDayOfWeek]?
        switch value {
        case "daily": frequency = .daily
        case "weekdays":
            frequency = .weekly
            days = [.monday, .tuesday, .wednesday, .thursday, .friday].map { EKRecurrenceDayOfWeek($0) }
        case "monthly": frequency = .monthly
        case "monthlyOnWeekday":
            frequency = .monthly
            let weekday = calendar.component(.weekday, from: start)
            let ordinal = (calendar.component(.day, from: start) - 1) / 7 + 1
            days = EKWeekday(rawValue: weekday).map { [EKRecurrenceDayOfWeek($0, weekNumber: ordinal)] }
        case "yearly": frequency = .yearly
        default: frequency = .weekly
        }
        let end = options.repeatUntil.flatMap { calendar.date(from: $0) }
            .flatMap { calendar.date(byAdding: DateComponents(day: 1, second: -1), to: calendar.startOfDay(for: $0)) }
            .map { EKRecurrenceEnd(end: $0) }
        return EKRecurrenceRule(recurrenceWith: frequency, interval: options.repeatEvery, daysOfTheWeek: days, daysOfTheMonth: nil,
                                monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: nil, end: end)
    }

    /// `existing` with the interval or end a change gave, the rest kept.
    static func changed(_ existing: EKRecurrenceRule, _ options: Options, calendar: Calendar) -> EKRecurrenceRule {
        let end = options.repeatUntil.flatMap { calendar.date(from: $0) }
            .flatMap { calendar.date(byAdding: DateComponents(day: 1, second: -1), to: calendar.startOfDay(for: $0)) }
            .map { EKRecurrenceEnd(end: $0) } ?? existing.recurrenceEnd
        return EKRecurrenceRule(recurrenceWith: existing.frequency, interval: options.repeatEveryGiven ? options.repeatEvery : existing.interval,
                                daysOfTheWeek: existing.daysOfTheWeek, daysOfTheMonth: existing.daysOfTheMonth,
                                monthsOfTheYear: existing.monthsOfTheYear, weeksOfTheYear: existing.weeksOfTheYear,
                                daysOfTheYear: existing.daysOfTheYear, setPositions: existing.setPositions, end: end)
    }

    /// The all-day span from `day` to `lastDay` (or one day); an error when lastDay is before day.
    static func allDaySpan(_ day: Date, lastDay: DateComponents?, calendar: Calendar) -> Result<(Date, Date), Failure> {
        let start = calendar.startOfDay(for: day)
        var last = start
        if let lastDay {
            guard let parsed = calendar.date(from: lastDay), calendar.startOfDay(for: parsed) >= start else {
                return .failure(Failure(message: "Error: lastDay must be on or after the event's first day."))
            }
            last = calendar.startOfDay(for: parsed)
        }
        guard let end = calendar.date(byAdding: .day, value: 1, to: last) else {
            return .failure(Failure(message: "Error: that range of days is out of bounds."))
        }
        return .success((start, end))
    }

    /// Place, calendar, alerts, notes and link onto `event`; the dates and repeat are the caller's.
    static func apply(_ options: Options, to event: EKEvent) {
        if let location = options.location { event.location = location.isEmpty ? nil : location }
        if let calendar = options.calendar { event.calendar = calendar }
        if let alerts = options.alerts {
            event.alarms = alerts.isEmpty ? nil : alerts.map { EKAlarm(relativeOffset: TimeInterval(-$0 * 60)) }
        }
        if let notes = options.notes { event.notes = notes.isEmpty ? nil : notes }
        if let url = options.url { event.url = url.isEmpty ? nil : URL(string: url) }
    }

    // MARK: add

    static func add(_ args: ToolArgumentValues, groups: Set<String>, extras: [CalendarOption] = [], describers: [CalendarOption] = []) -> String {
        guard let title = args.string("title") else { return "Error: a title is required." }
        let options: Options
        switch self.options(args, groups: groups, update: false) {
        case .success(let made): options = made
        case .failure(let error): return error.message
        }
        var calendar = Calendar.current
        if let zone = options.timeZone { calendar.timeZone = zone }
        guard let dateText = args.string("date"), let dateComponents = parseDateComponents(dateText),
              let day = calendar.date(from: dateComponents) else {
            return "Error: could not parse the given date. Use \"yyyy-MM-dd\"."
        }
        let start: Date, end: Date
        if options.allDay == true {
            switch allDaySpan(day, lastDay: options.lastDay, calendar: calendar) {
            case .success(let span): (start, end) = span
            case .failure(let error): return error.message
            }
        } else {
            guard let time = args.string("time") else {
                return "Error: a time is required" + (groups.contains(CalendarGroups.allDay) ? ", or allDay true for an all-day event." : ".")
            }
            guard let components = parseDateTimeComponents(date: dateText, time: time), let made = calendar.date(from: components) else {
                return "Error: could not parse the given date/time. Use \"yyyy-MM-dd\" and \"HH:mm\"."
            }
            if let error = durationError(args.int("durationMinutes")) { return error }
            start = made
            end = made.addingTimeInterval(TimeInterval((args.int("durationMinutes") ?? 60) * 60))
        }
        guard let target = options.calendar ?? store.defaultCalendarForNewEvents else {
            return "Error: No default calendar is available to add to."
        }
        let existed = CalendarAccess.hasEvent(titled: title, on: start)
        let event = EKEvent(eventStore: store)
        event.title = title
        event.calendar = target
        event.isAllDay = options.allDay == true
        event.startDate = start
        event.endDate = end
        if let zone = options.timeZone, !event.isAllDay { event.timeZone = zone }
        apply(options, to: event)
        if let rule = rule(options, start: start, calendar: calendar) { event.recurrenceRules = [rule] }
        if let refused = applyExtras(extras, args, to: event) { return refused }
        do {
            try store.save(event, span: event.hasRecurrenceRules ? .futureEvents : .thisEvent, commit: true)
        } catch {
            return "Error: \(error.localizedDescription)"
        }
        let when = event.isAllDay ? "on \(dateText), all day" : "on \(dateText) at \(args.string("time") ?? "")"
        return "Created event \"\(title)\" \(when). It reads: \(line(event, groups: groups, describers: describers))"
            + (existed ? AddCalendarEventTool.duplicateNote : "")
    }

    // MARK: update

    static func update(_ args: ToolArgumentValues, groups: Set<String>, extras: [CalendarOption] = [], describers: [CalendarOption] = []) -> String {
        guard let title = args.string("title") else { return "Error: the event's title is required." }
        guard let currentText = args.string("currentDate"), let onDate = parseDateComponents(currentText) else {
            return "Error: could not parse the given current date. Use \"yyyy-MM-dd\"."
        }
        var newDate: DateComponents?
        if let text = args.string("newDate") {
            guard let parsed = parseDateComponents(text) else { return "Error: could not parse the given new date. Use \"yyyy-MM-dd\"." }
            newDate = parsed
        }
        var newTime: DateComponents?
        if let text = args.string("newTime") {
            guard let parsed = parseTimeComponents(text) else { return "Error: could not parse the given new time. Use \"HH:mm\" (24-hour)." }
            newTime = parsed
        }
        let duration = args.int("durationMinutes")
        if let error = durationError(duration) { return error }
        let options: Options
        switch self.options(args, groups: groups, update: true) {
        case .success(let made): options = made
        case .failure(let error): return error.message
        }
        let atTime: DateComponents?
        switch currentTime(args) {
        case .success(let parsed): atTime = parsed
        case .failure(let error): return error.message
        }
        let event: EKEvent
        switch CalendarAccess.resolveOneEvent(title: title, onDate: onDate, atTime: atTime) {
        case .success(let resolved): event = resolved
        case .failure(let error): return "Error: \(error.message)"
        }

        // A repeat change is a property of the series; any other change to a repeating event needs to know which ones.
        let seriesChange = options.repeats != nil || options.repeatUntil != nil || options.repeatEveryGiven
        if let ask = askWhichOnes(event, title: title, date: currentText, verb: "change", groups: groups, args: args), !seriesChange {
            return ask
        }
        var calendar = Calendar.current
        if let zone = options.timeZone ?? (groups.contains(CalendarGroups.timeZone) ? event.timeZone : nil) { calendar.timeZone = zone }
        if let newTitle = args.string("newTitle") { event.title = newTitle }

        if options.allDay == true {
            let day = newDate.flatMap { calendar.date(from: $0) } ?? event.startDate!
            switch allDaySpan(day, lastDay: options.lastDay, calendar: calendar) {
            case .success(let span):
                event.isAllDay = true
                event.startDate = span.0
                event.endDate = span.1
            case .failure(let error): return error.message
            }
        } else {
            let leavingAllDay = options.allDay == false && event.isAllDay
            if leavingAllDay, newTime == nil { return "Error: newTime is needed to give the event a time again." }
            if newDate != nil || newTime != nil || duration != nil || leavingAllDay || options.timeZone != nil {
                var components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: event.startDate)
                if let newDate { (components.year, components.month, components.day) = (newDate.year, newDate.month, newDate.day) }
                if let newTime { (components.hour, components.minute) = (newTime.hour, newTime.minute) }
                guard let start = calendar.date(from: components) else { return "Error: Could not compute the event's new start time." }
                let existing = leavingAllDay ? 60 : Int(event.endDate.timeIntervalSince(event.startDate) / 60)
                guard let end = calendar.date(byAdding: .minute, value: duration ?? existing, to: start) else {
                    return "Error: Could not compute the event's new end time."
                }
                if leavingAllDay { event.isAllDay = false }
                event.startDate = start
                event.endDate = end
            }
        }
        if let zone = options.timeZone, !event.isAllDay { event.timeZone = zone }
        apply(options, to: event)
        var span = options.span
        if let value = options.repeats {
            event.recurrenceRules = value == "none" ? nil : rule(options, start: event.startDate, calendar: calendar).map { [$0] }
            span = .futureEvents  // a repeat is a property of the series from here on
        } else if options.repeatUntil != nil || options.repeatEveryGiven {
            // "Stop the weekly standup after this week": the series keeps its rule, with a new end or interval.
            guard let existing = event.recurrenceRules?.first else {
                return "Error: \"\(title)\" doesn't repeat; give repeat, e.g. \"weekly\", to make it repeat."
            }
            event.recurrenceRules = [changed(existing, options, calendar: calendar)]
            span = .futureEvents
        }
        if let refused = applyExtras(extras, args, to: event) { return refused }
        do {
            try store.save(event, span: span, commit: true)
        } catch {
            return "Error: \(error.localizedDescription)"
        }
        var later = span == .futureEvents && (event.hasRecurrenceRules || options.repeats == "none") ? " This one and every later one were changed." : ""
        if span == .thisEvent, event.hasRecurrenceRules { later = " It repeats; only the one on \(currentText) was changed." }
        return "Updated event \"\(title)\" (was on \(currentText)).\(later) It now reads: \(line(event, groups: groups, describers: describers))"
    }

    /// The event a change or delete names: its identifier with the occurrence's start, since every occurrence of a
    /// repeating event shares one identifier. nil when it names none.
    @Sendable static func target(_ args: ToolArgumentValues) -> [ToolTarget]? {
        guard let title = args.string("title"), let date = args.string("currentDate").flatMap(parseDateComponents),
              case .success(let atTime) = currentTime(args),
              case .success(let event) = CalendarAccess.resolveOneEvent(title: title, onDate: date, atTime: atTime) else { return nil }
        return [ToolTarget(id: "\(event.calendarItemIdentifier)@\(Int(event.startDate.timeIntervalSince1970))",
                           label: line(event, groups: []))]
    }

    /// For a change or delete of a repeating event that doesn't say which ones (no `applyTo`, with the Repeat group
    /// offering it): nothing is done, and the model is told to ask, as Calendar asks "This event only / All future
    /// events". nil when it can go ahead. Without the Repeat group there's no `applyTo` to give: only the
    /// one occurrence changes, and the result says so.
    static func askWhichOnes(_ event: EKEvent, title: String, date: String, verb: String, groups: Set<String>,
                             args: ToolArgumentValues) -> String? {
        guard event.hasRecurrenceRules, groups.contains(CalendarGroups.repeats), args.string("applyTo") == nil else { return nil }
        let how = event.recurrenceRules?.first.map(describe) ?? "repeats"
        return "Nothing was \(verb == "change" ? "changed" : "deleted"): \"\(title)\" \(how). Ask the user whether to \(verb) just the one "
            + "on \(date), or this one and every later one; then call again with applyTo thisEvent or futureEvents."
    }

    /// `currentTime`, which picks one of two events with the same title on `currentDate` (as 3.0's tools do). The 3.1
    /// rebuild of these tools left it out while the "found 2 events" error still asked for it: "move the 7am gym one
    /// to 6:30am" was refused whatever time the model gave (grand suite, 2026-11-07).
    static func currentTime(_ args: ToolArgumentValues) -> Result<DateComponents?, CalendarAccess.LookupError> {
        guard let text = args.string("currentTime")?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return .success(nil) }
        guard let parsed = parseTimeComponents(text) else {
            return .failure(CalendarAccess.LookupError(message: "Error: could not parse the given current time. Use \"HH:mm\" (24-hour)."))
        }
        return .success(parsed)
    }

    // MARK: delete

    static func delete(_ args: ToolArgumentValues, groups: Set<String>) -> String {
        guard let title = args.string("title") else { return "Error: the event's title is required." }
        guard let currentText = args.string("currentDate"), let onDate = parseDateComponents(currentText) else {
            return "Error: could not parse the given current date. Use \"yyyy-MM-dd\"."
        }
        let atTime: DateComponents?
        switch currentTime(args) {
        case .success(let parsed): atTime = parsed
        case .failure(let error): return error.message
        }
        let event: EKEvent
        switch CalendarAccess.resolveOneEvent(title: title, onDate: onDate, atTime: atTime) {
        case .success(let resolved): event = resolved
        case .failure(let error): return "Error: \(error.message)"
        }
        if let ask = askWhichOnes(event, title: title, date: currentText, verb: "delete", groups: groups, args: args) { return ask }
        let repeating = event.hasRecurrenceRules
        let future = groups.contains(CalendarGroups.repeats) && args.string("applyTo") == "futureEvents" && repeating
        do {
            try store.remove(event, span: future ? .futureEvents : .thisEvent, commit: true)
        } catch {
            return "Error: \(error.localizedDescription)"
        }
        return "Deleted event \"\(title)\" (was on \(currentText))"
            + (future ? ", and every later one in its series." : repeating ? ". It repeats; only the one on \(currentText) was deleted." : ".")
    }
}

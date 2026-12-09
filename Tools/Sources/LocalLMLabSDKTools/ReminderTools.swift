import EventKit
import Foundation
import LocalLMLabSDKCore
import FoundationModels

// The Reminders plug-in's tools, built from a runtime schema as Calendar's are (CalendarEventTools.swift):
// the core arguments plus the option groups the conversation picked (`RemindersPlugin.optionGroups`). The 3.0 tool
// types in RemindersTools.swift stay as they were, and the core wording is theirs.

/// Reminders' option groups, and the tools each adds arguments to.
enum ReminderGroups {
    static let list = "list", priority = "priority", alerts = "alerts", repeats = "repeat", details = "details"

    static let find = "getUpcomingReminders", add = "addReminder", update = "updateReminder", delete = "deleteReminder"

    /// `listNames` add triggers each: "Groceries list", and the name as the list spells it after to, on, from or in
    /// ("Add eggs to Groceries").
    static func all(listNames: [String]) -> [ToolOptionGroup] {
        let named = listNames.flatMap { name -> [String] in
            let escaped = NSRegularExpression.escapedPattern(for: name)
            return [#"(?i)\b"# + escaped + #" list\b"#, #"\b(to|on|from|in) (my |the )?"# + escaped + #"\b"#]
        }
        return [
            ToolOptionGroup(id: list, tools: [find, add, update], triggers: [
                #"\b[A-Z][a-z]+ list\b"#, #"(?i)\b(lists|which list)\b"#] + named),
            ToolOptionGroup(id: priority, tools: [add, update], triggers: [
                #"(?i)\b(urgent|important|priority|asap|top priority)\b"#]),
            // Not "remind me": every reminder request says it.
            ToolOptionGroup(id: alerts, tools: [add, update], triggers: [
                #"(?i)\b(alerts?|alarms?|notify|notification|nudge)\b"#,
                #"(?i)\b(\d+|an?|one|two|half an?) ?(minutes?|mins?|hours?|days?|weeks?) (before|ahead|early|earlier)\b"#,
                #"(?i)\b(the day before|the night before|beforehand|ahead of time|heads[- ]up)\b"#]),
            ToolOptionGroup(id: repeats, tools: [add, update], triggers: [
                #"(?i)\b(every|each|weekly|daily|nightly|monthly|yearly|annually|weekdays|repeat\w*|recurring)\b"#]),
            ToolOptionGroup(id: details, tools: [add, update], triggers: [
                #"https?://"#, #"(?i)\b(link|url|notes?)\b"#]),
        ]
    }

    static let priorities = ["high": 1, "medium": 5, "low": 9, "none": 0]

    /// What no group adds, said on add and update so the model doesn't do part of a request and report all of it.
    static let unsupported = "Subtasks, tags, flags and alerts by place (\"when I get home\") aren't available: say so plainly."
}

/// The four Reminders tools for one set of option groups.
struct ReminderTools: GroupedToolSet {
    let groups: Set<String>
    /// Ours removed, and a developer's added.
    let options: ReminderOptions
    /// Lists that can take reminders, and every reminder list: offered by name when Reminders access is granted, so
    /// the model picks one that exists. Empty: any name, checked when the tool runs.
    let writableLists: [String]
    let allLists: [String]

    init(groups: Set<String>, options: ReminderOptions = .standard, writableLists: [String]? = nil, allLists: [String]? = nil) {
        self.groups = groups
        self.options = options
        let granted = RemindersAccess.authorizationStatus == .fullAccess
        self.writableLists = writableLists ?? (granted ? ReminderEdits.lists(writable: true).map(\.title) : [])
        self.allLists = allLists ?? (granted ? ReminderEdits.lists(writable: false).map(\.title) : [])
    }

    private func has(_ group: String) -> Bool {
        groups.contains(group) && !options.removed.contains { $0.rawValue == group }
    }

    /// Whether the tool can set what `group` sets: ours is in, or a developer's option in the conversation covers it.
    private func can(_ group: String) -> Bool {
        has(group) || options.added.contains { groups.contains($0.id) && $0.covers.contains { $0.rawValue == group } }
    }

    private func extras(_ tool: ReminderOption.Tool) -> [ReminderOption] {
        options.added.filter { groups.contains($0.id) && $0.tools.contains(tool) }
    }

    private var describers: [ReminderOption] { options.added.filter { groups.contains($0.id) } }

    private func impact(_ base: ToolImpact, _ tool: ReminderOption.Tool) -> ToolImpact {
        extras(tool).compactMap(\.impact).reduce(base) { max($0, $1) }
    }

    func tools() -> [any Tool] { [find(), add(), update(), delete()] }

    // MARK: getUpcomingReminders

    func find() -> GroupedTool {
        var properties: [DynamicGenerationSchema.Property] = [
            int("days", "How many days to look through: ahead for open reminders, back for completed ones. Defaults to 7 if omitted, or 366 when text is given; at most 366."),
            choice("status", "\"open\" (the default) or \"completed\".", ["open", "completed"]),
            string("text", "Only reminders whose title or notes contain this, e.g. \"passport\". Omit for every reminder."),
        ]
        if has(ReminderGroups.list) {
            properties.append(names("lists", "Only reminders in these lists. Omit for every list.", allLists, many: true))
        }
        // "Which lists do I have?": the listing ends with every list's name once the group is in.
        let description = GetUpcomingRemindersTool.defaultDescription
            + (has(ReminderGroups.list) ? " It ends with the names of all the user's reminder lists, empty ones too." : "")
        let groups = groups, describers = describers
        return make(ReminderGroups.find, description, properties, impact: .read) { args in
            await ReminderEdits.find(args, groups: groups, describers: describers)
        }
    }

    // MARK: addReminder

    func add() -> GroupedTool {
        var properties: [DynamicGenerationSchema.Property] = [
            string("title", "The reminder's title.", optional: false),
            string("date", "Due date in yyyy-MM-dd format, e.g. \"2026-07-24\". Omit for no due date."),
            string("time", "Due time in 24-hour HH:mm format, e.g. \"19:00\" for 7pm. Omit for a date-only reminder with no specific time."),
        ]
        properties += optionProperties(update: false)
        properties += extras(.add).flatMap { $0.arguments.map { $0.property(change: false) } }
        var description = "Creates a new Reminder with a title and an optional due date/time. To change an existing reminder "
            + "(its due date, time or title), use updateReminder instead. Requires Reminders access to have been granted first."
        var cant: [String] = []
        if !can(ReminderGroups.details) { cant.append("notes or a link") }
        if !can(ReminderGroups.priority) { cant.append("a priority") }
        if !can(ReminderGroups.alerts) { cant.append("an earlier alert") }
        if !can(ReminderGroups.repeats) { cant.append("a repeat") }
        let otherList = can(ReminderGroups.list) ? nil : "add to a list other than the default"
        if let sentence = CalendarEventTools.cantSentence("set", cant, otherList) {
            description += " " + sentence + ": if the user asks for one of these, create the reminder without it and say plainly what wasn't set."
        }
        description += " " + ReminderGroups.unsupported
        let groups = groups, extras = extras(.add), describers = describers
        return make(ReminderGroups.add, description, properties, impact: impact(.mutate, .add)) { args in
            await ReminderEdits.add(args, groups: groups, extras: extras, describers: describers)
        }
    }

    // MARK: updateReminder

    func update() -> GroupedTool {
        var properties: [DynamicGenerationSchema.Property] = [
            string("title", "The exact title of the existing reminder to modify, exactly as shown by getUpcomingReminders.", optional: false),
            string("currentDate", "The reminder's CURRENT due date, yyyy-MM-dd, as getUpcomingReminders shows it; only to tell same-titled reminders apart. A new date goes in newDate."),
            string("newTitle", "New title. Omit to leave the title unchanged."),
            string("newDate", "The new due date, yyyy-MM-dd (\"move it to Friday\"). Omit to keep it."),
            string("newTime", "The new due time, 24-hour HH:mm: \"15:00\" for \"3pm\". Never its current time. Omit to keep it. On a reminder with no due date, give newDate too; a time alone means today."),
            bool("isCompleted", "Mark the reminder completed (true) or incomplete (false). Omit to leave completion status unchanged."),
        ]
        properties += optionProperties(update: true)
        properties += extras(.update).flatMap { $0.arguments.map { $0.property(change: true) } }
        // The first sentence names what the groups add, as Calendar's does: Apple's tool step reads only it.
        var changes = ["title", "due date/time", "completion"]
        if has(ReminderGroups.list) { changes.append("list") }
        if has(ReminderGroups.priority) { changes.append("priority") }
        if has(ReminderGroups.alerts) { changes.append("alerts") }
        if has(ReminderGroups.repeats) { changes.append("repeat") }
        if has(ReminderGroups.details) { changes.append("notes, link") }
        let what = changes.count == 3 ? "title, due date/time, and/or completion status"
            : changes.dropLast().joined(separator: ", ") + " and/or " + changes.last!
        // Shorter than 3.0's: the same rules, fewer tokens.
        var description = "Modifies an existing Reminder — \(what). Find it by its exact title from getUpcomingReminders, "
            + "with currentDate when titles repeat. Give only what changes."
        var cant: [String] = []
        if !can(ReminderGroups.details) { cant.append("notes or a link") }
        if !can(ReminderGroups.priority) { cant.append("the priority") }
        if !can(ReminderGroups.alerts) { cant.append("its alerts") }
        if !can(ReminderGroups.repeats) { cant.append("the repeat") }
        if !can(ReminderGroups.list) { cant.append("the list") }
        if let sentence = CalendarEventTools.cantSentence("change", cant, nil) {
            description += " " + sentence + ": say so plainly if the user asks."
        }
        description += " " + ReminderGroups.unsupported
        let groups = groups, extras = extras(.update), describers = describers
        return make(ReminderGroups.update, description, properties, impact: impact(.mutate, .update), resolve: ReminderEdits.target) { args in
            await ReminderEdits.update(args, groups: groups, extras: extras, describers: describers)
        }
    }

    // MARK: deleteReminder

    func delete() -> GroupedTool {
        let properties: [DynamicGenerationSchema.Property] = [
            string("title", "The exact title of the reminder to delete, exactly as shown by getUpcomingReminders.", optional: false),
            string("currentDate", "The reminder's due date, in yyyy-MM-dd format, if known — only needed to disambiguate reminders that share a title."),
        ]
        return make(ReminderGroups.delete, DeleteReminderTool.defaultDescription, properties, impact: .destructive, resolve: ReminderEdits.target) { args in
            await ReminderEdits.delete(args)
        }
    }

    // MARK: the option groups' arguments

    private func optionProperties(update: Bool) -> [DynamicGenerationSchema.Property] {
        var properties: [DynamicGenerationSchema.Property] = []
        if has(ReminderGroups.list) {
            properties.append(names("list", update ? "The list to move it to." : "Which list to add it to, e.g. \"Groceries\". Omit for the default list.",
                                    writableLists, many: false))
        }
        if has(ReminderGroups.priority) {
            properties.append(choice("priority", update ? "Its priority from now on; none clears it." : "How important it is. Omit for none.",
                                     ["high", "medium", "low", "none"]))
        }
        if has(ReminderGroups.alerts) {
            properties.append(.init(name: "alertMinutesBefore", description: update
                ? "Its early alerts from now on, in minutes before the due time, e.g. [60]; [] removes them. Omit to keep them."
                : "Early alerts, in minutes before the due time, e.g. [1440] for the day before. Needs a due time; it also alerts at the due time.",
                schema: DynamicGenerationSchema(arrayOf: DynamicGenerationSchema(type: Int.self)), isOptional: true))
        }
        if has(ReminderGroups.repeats) {
            let values = CalendarGroups.repeatValues + (update ? ["none"] : [])
            properties.append(choice("repeat", "How often it repeats from its due date" + (update ? " from now on" : "")
                + "; monthlyOnWeekday is e.g. every first Thursday. A repeat needs a due date."
                + (update ? " none stops it repeating. Omit to keep it." : " Omit for a one-time reminder."), values))
            properties.append(int("repeatEvery", "Repeats every N days, weeks, months or years, e.g. 2. Defaults to 1."))
            properties.append(string("repeatUntil", update
                ? "The last day it repeats, yyyy-MM-dd. Alone, it ends a repeating reminder after that day."
                : "The last day it repeats, yyyy-MM-dd. Omit for no end."))
        }
        if has(ReminderGroups.details) {
            properties.append(string("notes", update ? "Its notes, replacing any there. An empty string removes them." : "Notes on the reminder."))
            properties.append(string("url", update ? "A link; an empty string removes it." : "A link, e.g. an article to read."))
        }
        return properties
    }
}

// MARK: - EventKit

/// What the Reminders tools do to EventKit. Every argument is checked before anything is saved, as Calendar's are.
enum ReminderEdits {
    static var store: EKEventStore { RemindersAccess.store }

    static func lists(writable: Bool) -> [EKCalendar] {
        store.calendars(for: .reminder).filter { !writable || $0.allowsContentModifications }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    typealias Failure = CalendarEdits.Failure

    /// Lists by the names a model gave, case-insensitive; an unknown name is an error listing the real ones.
    static func lists(named names: [String], writable: Bool) -> Result<[EKCalendar], Failure> {
        let all = lists(writable: writable)
        var found: [EKCalendar] = []
        for name in names {
            let wanted = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let bare = wanted.replacingOccurrences(of: #"(?i)\s+list$"#, with: "", options: .regularExpression)
            guard let list = all.first(where: { $0.title.caseInsensitiveCompare(wanted) == .orderedSame
                || $0.title.caseInsensitiveCompare(bare) == .orderedSame }) else {
                let known = all.map { "\"\($0.title)\"" }.joined(separator: ", ")
                return .failure(Failure(message: "Error: no reminder list named \"\(wanted)\"" + (writable ? " that can take reminders" : "")
                    + (known.isEmpty ? "." : ". The lists are: \(known).")))
            }
            found.append(list)
        }
        return .success(found)
    }

    /// The reminder a change or delete names, for the SDK's approval check. nil when it names none.
    @Sendable static func target(_ args: ToolArgumentValues) async -> [ToolTarget]? {
        guard let title = args.string("title") else { return nil }
        let due = args.string("currentDate").flatMap(parseDateComponents)
        guard case .success(let found) = await RemindersAccess.resolveOneReminder(title: title, dueDate: due, completing: args.bool("isCompleted"))
        else { return nil }
        return [ToolTarget(id: found.reminder.calendarItemIdentifier, label: reads(found.reminder, groups: []))]
    }

    // MARK: find

    static func find(_ args: ToolArgumentValues, groups: Set<String>, describers: [ReminderOption] = []) async -> String {
        let text = args.string("text")
        let asked = args.int("days") ?? (text == nil ? SearchWindow.defaultDays : SearchWindow.maxDays)
        let days = min(max(asked, 1), SearchWindow.maxDays)
        let cut = asked > SearchWindow.maxDays ? " (Only \(SearchWindow.maxDays) days are listed at a time.)" : ""
        var only: [EKCalendar]?
        if groups.contains(ReminderGroups.list), let names = args.strings("lists"), !names.isEmpty {
            switch lists(named: names, writable: false) {
            case .success(let found): only = found
            case .failure(let error): return error.message
            }
        }
        let matching = text.map { " matching \"\($0)\"" } ?? ""
        let names = groups.contains(ReminderGroups.list) ? "\nYour lists: " + lists(writable: false).map(\.title).joined(separator: ", ") : ""
        if args.string("status")?.lowercased() == "completed" {
            let done = await RemindersAccess.completedReminders(days: days, lists: only, text: text, describers: describers)
            guard !done.isEmpty else { return "No reminders\(matching) were completed in the last \(days) day(s)." + cut + names }
            return done.prefix(SearchWindow.maxListed).map { line($0, groups: groups) }.joined(separator: "\n") + SearchWindow.more(done.count) + cut + names
        }
        let open = await RemindersAccess.openReminders(days: days, lists: only, text: text, describers: describers)
        guard !open.isEmpty else {
            return "No open reminders\(matching): none overdue, none due in the next \(days) day(s), none without a due date." + cut + names
        }
        return open.prefix(SearchWindow.maxListed).map { line($0, groups: groups) }.joined(separator: "\n") + SearchWindow.more(open.count) + cut + names
    }

    /// One reminder as the listing shows it: the 3.0 line, plus what the conversation's groups can change, so the
    /// model can check its work.
    static func line(_ reminder: RemindersAccess.ReminderSummary, groups: Set<String>) -> String {
        let line = GetUpcomingRemindersTool.line(reminder)
        var more: [String] = []
        // EventKit's 1–4 are high, 5 medium, 6–9 low (the Reminders app sets 1, 5 and 9); 0 is none.
        if groups.contains(ReminderGroups.priority), reminder.priority != 0 {
            more.append(reminder.priority < 5 ? "priority high" : reminder.priority == 5 ? "priority medium" : "priority low")
        }
        if groups.contains(ReminderGroups.repeats), let repeats = reminder.repeats { more.append(repeats) }
        if groups.contains(ReminderGroups.alerts), !reminder.alertMinutes.isEmpty {
            more.append("alerts " + reminder.alertMinutes.map { "\($0) min" }.joined(separator: ", ") + " before")
        }
        if groups.contains(ReminderGroups.details) {
            if let url = reminder.url { more.append("link \(url)") }
            if let notes = reminder.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
                let flat = notes.replacingOccurrences(of: "\n", with: " ")
                more.append("notes \"" + (flat.count > 120 ? flat.prefix(120) + "…" : flat) + "\"")
            }
        }
        more += reminder.extras
        return more.isEmpty ? line : line + " [" + more.joined(separator: "; ") + "]"
    }

    // MARK: the options, checked

    /// The option groups' values a call sent, each checked; only the groups the tool has are read. The repeat's are
    /// Calendar's, so its rules are made the same way.
    struct Options {
        var list: EKCalendar?
        var priority: Int?
        var alerts: [Int]?
        var repeating = CalendarEdits.Options()
        var notes: String?
        var url: String?

        var changesRepeat: Bool { repeating.repeats != nil || repeating.repeatUntil != nil || repeating.repeatEveryGiven }
    }

    static func options(_ args: ToolArgumentValues, groups: Set<String>, update: Bool) -> Result<Options, Failure> {
        var options = Options()
        if groups.contains(ReminderGroups.list), let name = args.string("list") {
            switch lists(named: [name], writable: true) {
            case .success(let found): options.list = found.first
            case .failure(let error): return .failure(error)
            }
        }
        if groups.contains(ReminderGroups.priority), let name = args.string("priority") {
            guard let value = ReminderGroups.priorities[name.lowercased()] else {
                return .failure(Failure(message: "Error: priority must be high, medium, low or none."))
            }
            options.priority = value
        }
        if groups.contains(ReminderGroups.alerts), let minutes = args.ints("alertMinutesBefore") {
            guard minutes.count <= 10, minutes.allSatisfy({ (0...40_320).contains($0) }) else {
                return .failure(Failure(message: "Error: alertMinutesBefore takes at most 10 alerts, each 0 to 40,320 minutes (four weeks) before the due time."))
            }
            options.alerts = minutes
        }
        if groups.contains(ReminderGroups.repeats) {
            // Calendar's checks, on the same argument names.
            switch CalendarEdits.options(args, groups: [CalendarGroups.repeats], update: update) {
            case .success(let made): options.repeating = made
            case .failure(let error): return .failure(error)
            }
        }
        if groups.contains(ReminderGroups.details) {
            options.notes = update ? args.raw("notes") : args.string("notes")
            if let url = update ? args.raw("url") : args.string("url") {
                guard url.isEmpty || (URL(string: url)?.scheme?.isEmpty == false) else {
                    return .failure(Failure(message: "Error: url must be a full link, such as \"https://example.com/article\"."))
                }
                options.url = url
            }
        }
        return .success(options)
    }

    /// List, priority, alerts, notes and link onto `reminder`; the due date and repeat are the caller's. Early alerts
    /// replace the relative ones; the alert at the due time stays.
    static func apply(_ options: Options, to reminder: EKReminder) {
        if let list = options.list { reminder.calendar = list }
        if let priority = options.priority { reminder.priority = priority }
        if let alerts = options.alerts {
            let atDue = (reminder.alarms ?? []).filter { $0.absoluteDate != nil }
            reminder.alarms = atDue + alerts.map { EKAlarm(relativeOffset: TimeInterval(-$0 * 60)) }
        }
        if let notes = options.notes { reminder.notes = notes.isEmpty ? nil : notes }
        if let url = options.url { reminder.url = url.isEmpty ? nil : URL(string: url) }
    }

    /// The repeat a call asked for onto `reminder`, from its due date; an error when it has none to repeat from.
    static func applyRepeat(_ options: Options, to reminder: EKReminder, title: String) -> Failure? {
        guard options.changesRepeat else { return nil }
        let calendar = Calendar.current
        if let value = options.repeating.repeats {
            if value == "none" {
                reminder.recurrenceRules = nil
                return nil
            }
            guard let due = reminder.dueDateComponents.flatMap({ calendar.date(from: $0) }) else {
                return Failure(message: "Error: a repeat needs a due date; give date (or newDate) as well.")
            }
            reminder.recurrenceRules = CalendarEdits.rule(options.repeating, start: due, calendar: calendar).map { [$0] }
            return nil
        }
        // "Stop the trash reminder after December": the rule stays, with a new end or interval.
        guard let existing = reminder.recurrenceRules?.first else {
            return Failure(message: "Error: \"\(title)\" doesn't repeat; give repeat, e.g. \"weekly\", to make it repeat.")
        }
        reminder.recurrenceRules = [CalendarEdits.changed(existing, options.repeating, calendar: calendar)]
        return nil
    }

    /// The reminder as a listing would show it, for the reply after a change.
    /// A developer's options' `apply`, in order, before the save: an error stops it.
    static func applyExtras(_ extras: [ReminderOption], _ args: ToolArgumentValues, to reminder: EKReminder) -> String? {
        for option in extras {
            do { try option.apply?(args, reminder) } catch let error as OptionError {
                return "Error: \(error.message)"
            } catch {
                return "Error: \(option.id): \(error.localizedDescription)"
            }
        }
        return nil
    }

    static func reads(_ reminder: EKReminder, groups: Set<String>, describers: [ReminderOption] = []) -> String {
        let due = reminder.dueDateComponents.flatMap { Calendar.current.date(from: $0) }
        return line(RemindersAccess.summary(of: reminder, due: due, timing: nil, describers: describers), groups: groups)
    }

    // MARK: add

    static func add(_ args: ToolArgumentValues, groups: Set<String>, extras: [ReminderOption] = [], describers: [ReminderOption] = []) async -> String {
        guard let title = args.string("title") else { return "Error: a title is required." }
        var due: DateComponents?
        if let date = args.string("date") {
            guard var parsed = parseDateComponents(date) else {
                return dateFailure(date, "Error: could not parse the given due date. Use \"yyyy-MM-dd\".")
            }
            if let time = args.string("time") {
                guard let clock = parseTimeComponents(time) else { return "Error: could not parse the given due time. Use \"HH:mm\" (24-hour)." }
                (parsed.hour, parsed.minute) = (clock.hour, clock.minute)
            }
            due = parsed
        }
        let options: Options
        switch self.options(args, groups: groups, update: false) {
        case .success(let made): options = made
        case .failure(let error): return error.message
        }
        if options.alerts?.isEmpty == false, due?.hour == nil {
            return "Error: alertMinutesBefore needs a due time: give date and time as well."
        }
        guard let list = options.list ?? store.defaultCalendarForNewReminders() else {
            return "Error: No default Reminders list is available to add to."
        }
        let existing = await RemindersAccess.openReminders(titled: title)
        let reminder = EKReminder(eventStore: store)
        reminder.title = title
        reminder.calendar = list
        reminder.dueDateComponents = due
        // As 3.0's addReminder: an alert at the due time, none for a day-only due date.
        if let at = RemindersAccess.alarmDate(for: due) { reminder.addAlarm(EKAlarm(absoluteDate: at)) }
        apply(options, to: reminder)
        if let failure = applyRepeat(options, to: reminder, title: title) { return failure.message }
        if let refused = applyExtras(extras, args, to: reminder) { return refused }
        do {
            try store.save(reminder, commit: true)
        } catch {
            return "Error: \(error.localizedDescription)"
        }
        return "Created reminder \"\(title)\". It reads: \(reads(reminder, groups: groups, describers: describers))"
            + (existing.first.map { AddReminderTool.duplicateNote(due: $0) } ?? "")
    }

    // MARK: update

    static func update(_ args: ToolArgumentValues, groups: Set<String>, extras: [ReminderOption] = [], describers: [ReminderOption] = []) async -> String {
        guard let title = args.string("title") else { return "Error: the reminder's title is required." }
        var current: DateComponents?
        if let text = args.string("currentDate") {
            guard let parsed = parseDateComponents(text) else {
                return dateFailure(text, "Error: could not parse the given current due date. Use \"yyyy-MM-dd\".")
            }
            current = parsed
        }
        var newDate: DateComponents?
        if let text = args.string("newDate") {
            guard let parsed = parseDateComponents(text) else {
                return dateFailure(text, "Error: could not parse the given new due date. Use \"yyyy-MM-dd\".")
            }
            newDate = parsed
        }
        var newTime: DateComponents?
        if let text = args.string("newTime") {
            guard let parsed = parseTimeComponents(text) else { return "Error: could not parse the given new due time. Use \"HH:mm\" (24-hour)." }
            newTime = parsed
        }
        let options: Options
        switch self.options(args, groups: groups, update: true) {
        case .success(let made): options = made
        case .failure(let error): return error.message
        }
        let isCompleted = args.bool("isCompleted")
        let reminder: EKReminder
        var notes: [String] = []
        switch await RemindersAccess.resolveOneReminder(title: title, dueDate: current, completing: isCompleted) {
        case .success(let resolved):
            reminder = resolved.reminder
            if let note = resolved.note { notes.append(note) }
        case .failure(let error): return "Error: \(error.message)"
        }
        if let newTitle = args.string("newTitle") { reminder.title = newTitle }
        if newDate != nil || newTime != nil {
            switch RemindersAccess.mergedDueDate(existing: reminder.dueDateComponents, newDate: newDate, newTime: newTime) {
            case .failure(let error): return "Error: \(error.message)"
            case .success(let merged):
                let previous = reminder.dueDateComponents
                reminder.dueDateComponents = merged.components
                reminder.alarms = RemindersAccess.movedAlarms(reminder.alarms ?? [], from: previous, to: merged.components)
                if let note = merged.note { notes.append(note) }
            }
        }
        if let isCompleted { reminder.isCompleted = isCompleted }
        if options.alerts?.isEmpty == false, reminder.dueDateComponents?.hour == nil {
            return "Error: alertMinutesBefore needs a due time: give newTime (and newDate if it has no due date) as well."
        }
        apply(options, to: reminder)
        if let failure = applyRepeat(options, to: reminder, title: title) { return failure.message }
        if let refused = applyExtras(extras, args, to: reminder) { return refused }
        do {
            try store.save(reminder, commit: true)
        } catch {
            return "Error: \(error.localizedDescription)"
        }
        let note = notes.isEmpty ? "" : " (\(notes.joined(separator: "; ")))"
        return "Updated reminder \"\(title)\"\(note). It now reads: \(reads(reminder, groups: groups, describers: describers))"
    }

    // MARK: delete

    static func delete(_ args: ToolArgumentValues) async -> String {
        guard let title = args.string("title") else { return "Error: the reminder's title is required." }
        var current: DateComponents?
        if let text = args.string("currentDate") {
            guard let parsed = parseDateComponents(text) else {
                return dateFailure(text, "Error: could not parse the given due date. Use \"yyyy-MM-dd\".")
            }
            current = parsed
        }
        let result = await RemindersAccess.deleteReminder(title: title, dueDate: current)
        if let error = result.error { return "Error: \(error)" }
        guard result.success else { return "Error: could not delete the reminder." }
        if let note = result.note { return "Deleted reminder \"\(title)\" (\(note))." }
        return "Deleted reminder \"\(title)\"."
    }
}

import EventKit
import Foundation
import LocalLMLabSDKCore
import FoundationModels

// The six on-Mac connectors as plug-ins. Internal: an app gets them through `SystemTools`, so they
// never clash with Core's frozen 3.0 types of the same names.

/// The current date and time.
struct ClockPlugin: ToolPlugin {
    public let id: PluginID = "locallmlab.clock"
    public let displayName = "Clock"
    public let card = CapabilityCard(
        summary: "The current date and time, here or in another time zone or city.",
        keywords: ["time", "date", "today", "now", "day of the week", "time zone"], namedByRequests: true,
        deciderTopic: "the current time or date, here or somewhere else, or how long until or since a date")
        // Asked as the decider (OpenJev) reads best, tuned on Qwen3-4B: the best of four candidate
        // questions on a labelled set of tool requests (tool-matcher-eval --tune-topics).
        .asking("Does the text ask what time or date it is, here or in another place?")
            .choosing("the time or date now, here or in another place")
    public init() {}
    public func makeTools() -> [any Tool] { [ClockTool()] }
}

/// Current weather for a place, over the network (no location permission: the model names the
/// place).
struct WeatherPlugin: ToolPlugin {
    public let id: PluginID = "locallmlab.weather"
    public let displayName = "Weather"
    public let card = CapabilityCard(
        summary: "Current weather and forecast for a named place.",
        keywords: ["weather", "forecast", "temperature", "rain", "wind"], namedByRequests: true,
        deciderTopic: "the weather or forecast somewhere: temperature, rain, snow or wind")
        // Asked as the decider (OpenJev) reads best, tuned on Qwen3-4B: the best of four candidate
        // questions on a labelled set of tool requests (tool-matcher-eval --tune-topics).
        .asking("Does the text ask about the weather or a forecast?")
            .choosing("the weather or a forecast")
    /// Hourly: `hours` on getWeather, once a message asks about a time of day.
    public let optionGroups = WeatherGroups.all()
    public init() {}
    public func makeTools() -> [any Tool] { [WeatherTool()] }
    public func makeTools(groups: Set<String>) -> [any Tool] {
        groups.contains(WeatherGroups.hourly) ? [WeatherTools().hourly()] : [WeatherTool()]
    }
}

/// The user's calendar: upcoming events, add, change, delete.
struct CalendarPlugin: ToolPlugin {
    public let id: PluginID = "locallmlab.calendar"
    public let displayName = "Calendar"
    public let card = CapabilityCard(
        summary: "Read, add, change and delete events in the user's calendar.",
        keywords: ["calendar", "event", "meeting", "appointment", "schedule", "agenda"],
        // All four together: "move it to 2pm" needs the list to find it and the update to change it; with only
        // the add tool offered, a change becomes a second event.
        essentialTools: ["getUpcomingEvents", "addCalendarEvent", "updateCalendarEvent", "deleteCalendarEvent"],
        namedByRequests: true,
        deciderTopic: "the user's calendar: events, meetings or appointments, what's scheduled when, or adding, moving or cancelling one")
        // Asked as the decider (OpenJev) reads best, tuned on Qwen3-4B: the best of four candidate
        // questions on a labelled set of tool requests (tool-matcher-eval --tune-topics).
        .asking("Is the text about the user's calendar: events, meetings or appointments, what's scheduled when, or adding, moving or cancelling one?")
            .choosing("the user's calendar: schedule, events, meetings or appointments")
    public let requiredPermissions: Set<PluginPermission> = [.calendar]
    /// Place, all-day, calendar, alerts, repeat, details and time zone: each one's arguments reach the
    /// model only once the conversation needs them.
    public let optionGroups: [ToolOptionGroup]

    /// Ours less the ones removed, plus a developer's, clash-checked.
    let options: CalendarOptions

    /// `calendarNames`: the user's calendars, each of which picks the calendar group as "<name> calendar"; by default
    /// read from Calendar when access was already granted (never asks).
    init(calendarNames: [String]? = nil, options: CalendarOptions = .standard) {
        let options = options.checked(plugin: "Calendar")
        self.options = options
        optionGroups = CalendarGroups.all(calendarNames: calendarNames
            ?? (CalendarAccess.isAuthorized ? CalendarEdits.calendars(writable: false).map(\.title) : []))
            .filter { group in !options.removed.contains { $0.rawValue == group.id } }
            + options.added.map(\.group)
    }

    /// The core tools, with none of the option groups.
    public func makeTools() -> [any Tool] { makeTools(groups: []) }

    public func makeTools(groups: Set<String>) -> [any Tool] {
        CalendarEventTools(groups: groups, options: options).tools()
    }
}

/// The user's reminders: upcoming, add, change (including complete), delete.
struct RemindersPlugin: ToolPlugin {
    public let id: PluginID = "locallmlab.reminders"
    public let displayName = "Reminders"
    public let card: CapabilityCard
    public let requiredPermissions: Set<PluginPermission> = [.reminders]
    /// List, priority, alerts, repeat and details, each added to the tools only once the conversation
    /// needs it. The list group's triggers include the user's list names.
    public let optionGroups: [ToolOptionGroup]
    /// Ours less the ones removed, plus a developer's, clash-checked.
    let options: ReminderOptions

    /// `listNames`: the user's reminder lists, each of which names the plug-in as "<list> list" ("Groceries list");
    /// by default read from Reminders when access was already granted (never asks).
    init(listNames: [String]? = nil, options: ReminderOptions = .standard) {
        let listNames = listNames ?? Self.grantedListNames()
        let options = options.checked(plugin: "Reminders")
        self.options = options
        optionGroups = ReminderGroups.all(listNames: listNames).filter { group in !options.removed.contains { $0.rawValue == group.id } }
            + options.added.map(\.group)
        // Lists and checking items off are in the summary: Apple's matcher reads only it, and "Add milk to my Groceries
        // list" and "Mark 'water the plants' as done" got no tools.
        card = CapabilityCard(
            summary: "Read, add, complete, change and delete the user's reminders, to-dos and lists (such as a shopping "
                + "or grocery list): add items to a list, mark them done, move them to another day.",
            keywords: ["reminder", "to-do", "todo", "task", "remind me", "due", "list", "shopping", "grocery", "groceries",
                       "done", "check off", "finished"],
            // All four together: a change offered only getUpcomingReminders and addReminder, so "make it due today" and
            // "change the time to 2pm" each added another reminder (Yet Another Chat, 2026-10-29).
            essentialTools: ["getUpcomingReminders", "addReminder", "updateReminder", "deleteReminder"],
            // With "list" after it, so a list called "Work" doesn't take "the work folder".
            names: listNames.map { "\($0) list" },
            namedByRequests: true,
            deciderTopic: "the user's reminders, to-dos, tasks or checklists: adding, finding or completing them, or what's due, done or still open")
        // Asked as the decider (OpenJev) reads best, tuned on Qwen3-4B: the best of four candidate
        // questions on a labelled set of tool requests (tool-matcher-eval --tune-topics).
        .asking("Is the text about the user's reminders, to-dos, tasks or checklists: adding, finding or completing them, or what's due, done or still open?")
            .choosing("the user's reminders, to-dos or lists, such as a shopping list")
    }

    /// The reminder lists' titles when Reminders access is already granted; empty otherwise, without asking.
    static func grantedListNames() -> [String] {
        guard RemindersAccess.authorizationStatus == .fullAccess else { return [] }
        return RemindersAccess.store.calendars(for: .reminder).map(\.title)
    }
    public func makeTools() -> [any Tool] { makeTools(groups: []) }
    public func makeTools(groups: Set<String>) -> [any Tool] { ReminderTools(groups: groups, options: options).tools() }
}

/// The user's contacts: search, list, add, change, delete.
struct ContactsPlugin: ToolPlugin {
    public let id: PluginID = "locallmlab.contacts"
    public let displayName = "Contacts"
    public let card = CapabilityCard(
        summary: "Find, list, add, change and delete people in the user's contacts, with their phone numbers, emails and addresses.",
        keywords: ["contact", "phone number", "email address", "address book", "person"],
        // All five together, as Reminders and Calendar: "Lee has moved, save that on Lee's card" was offered search, list,
        // add and delete but not update (tool-matcher-eval p07, 2026-10-29), so a change could become a second Lee.
        essentialTools: ["searchContacts", "listContacts", "addContact", "updateContact", "deleteContact"],
        namedByRequests: true,
        deciderTopic: "looking up, adding or changing a person: their name, phone number, email, address or workplace")
        // Asked as the decider (OpenJev) reads best, tuned on Qwen3-4B: the best of four candidate
        // questions on a labelled set of tool requests (tool-matcher-eval --tune-topics).
        .asking("Is the text about looking up, adding or changing a person: their name, phone number, email, address or workplace?")
            .choosing("a person in the user's contacts: phone, email, address, birthday or job")
    public let requiredPermissions: Set<PluginPermission> = [.contacts]
    /// Labels, work, personal and links, each added to add and change only once the conversation needs it.
    public let optionGroups: [ToolOptionGroup]
    /// Ours less the ones removed, plus a developer's, clash-checked; their keys join every fetch.
    let options: ContactOptions
    init(options: ContactOptions = .standard) {
        let options = options.checked(plugin: "Contacts")
        self.options = options
        optionGroups = ContactGroups.all().filter { group in !options.removed.contains { $0.rawValue == group.id } }
            + options.added.map(\.group)
        ContactOptionRegistry.register(options.added)
    }
    public func makeTools() -> [any Tool] { makeTools(groups: []) }
    public func makeTools(groups: Set<String>) -> [any Tool] { ContactTools(groups: groups, options: options).tools() }
}

/// Where the user is (the Mac's location: the user is with their Mac).
struct LocationPlugin: ToolPlugin {
    public let id: PluginID = "locallmlab.location"
    public let displayName = "Location"
    /// In the user's words, since that's what it's matched against: "where I am" went unmatched, and the model
    /// guessed a city from the time zone instead (doc 41). Read only by the selector, not the chat model.
    public let card = CapabilityCard(
        summary: "The user's current location (city and coordinates), for requests about where the user is: where I am, near me, here, local.",
        keywords: ["where I am", "where am I", "my location", "location", "near me", "nearby", "here", "local", "current city"],
        namedByRequests: true,
        deciderTopic: "where the user is right now, or places near them")
        // Asked as the decider (OpenJev) reads best, tuned on Qwen3-4B: the best of four candidate
        // questions on a labelled set of tool requests (tool-matcher-eval --tune-topics).
        .asking("Does the text ask where the user is?")
            .choosing("where the user is, or what is near them")
    public let requiredPermissions: Set<PluginPermission> = [.location]
    public init() {}
    public func makeTools() -> [any Tool] { [GetCurrentLocationTool()] }
}

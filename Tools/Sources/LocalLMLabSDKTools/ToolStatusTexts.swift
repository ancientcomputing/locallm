import Foundation
import LocalLMLabSDKCore
import FoundationModels

// The built-in connectors' words for a call's row, which Components used to look up by tool name. The
// 3.1 tools give them through `ToolStatusTextProviding`; the 3.0 tool types, frozen in Core through 3.1, give them
// here. Components keeps its own lookup only for calls saved before records carried the text.

enum ToolStatusTexts {
    static let builtIn: [String: ToolStatusText] = [
        "getUpcomingEvents": .init(doing: "Checking your calendar", done: "Checked your calendar"),
        "addCalendarEvent": .init(doing: "Adding an event to your calendar", done: "Added an event to your calendar"),
        "updateCalendarEvent": .init(doing: "Changing an event in your calendar", done: "Changed an event in your calendar"),
        "deleteCalendarEvent": .init(doing: "Deleting an event from your calendar", done: "Deleted an event from your calendar"),
        "getUpcomingReminders": .init(doing: "Checking your reminders", done: "Checked your reminders"),
        "addReminder": .init(doing: "Adding a reminder", done: "Added a reminder"),
        "updateReminder": .init(doing: "Changing a reminder", done: "Changed a reminder"),
        "deleteReminder": .init(doing: "Deleting a reminder", done: "Deleted a reminder"),
        "searchContacts": .init(doing: "Looking in your contacts", done: "Looked in your contacts"),
        "listContacts": .init(doing: "Looking in your contacts", done: "Looked in your contacts"),
        "addContact": .init(doing: "Adding a contact", done: "Added a contact"),
        "updateContact": .init(doing: "Changing a contact", done: "Changed a contact"),
        "deleteContact": .init(doing: "Deleting a contact", done: "Deleted a contact"),
        "getCurrentTime": .init(doing: "Checking the time", done: "Checked the time"),
        "getWeather": .init(doing: "Checking the weather", done: "Checked the weather"),
        "getCurrentLocation": .init(doing: "Finding your location", done: "Found your location"),
    ]
}

@available(macOS 26.0, *)
extension GetUpcomingEventsTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension AddCalendarEventTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension UpdateCalendarEventTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension DeleteCalendarEventTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension GetUpcomingRemindersTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension AddReminderTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension UpdateReminderTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension DeleteReminderTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension SearchContactsTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension ListContactsTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension AddContactTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension UpdateContactTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension DeleteContactTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
extension ClockTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
extension WeatherTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}
@available(macOS 26.0, *)
extension GetCurrentLocationTool: ToolStatusTextProviding {
    public func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }
}

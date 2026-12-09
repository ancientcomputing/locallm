import Foundation
import LocalLMLabSDKCore

/// The Mac's own apps as tools: Calendar, Reminders, Contacts, Weather, Clock and Location, each a plug-in
/// with the same id and tool names as Core's 3.0 ones (`locallmlab.calendar`, `addCalendarEvent`), so saved chats and
/// permissions carry over. Calendar, Reminders and Contacts cover most of what Apple's frameworks offer, in option
/// groups sent to the model only when the conversation needs them.
///
/// Use one copy of a plug-in: these, or Core's 3.0 ones, not both.
public enum SystemTools {
    /// Calendar. `calendarNames`: the user's calendars, which pick the calendar group ("Family calendar"); by default
    /// read from Calendar when access is already granted (never asks).
    public static func calendar(calendarNames: [String]? = nil, options: CalendarOptions = .standard) -> any ToolPlugin {
        CalendarPlugin(calendarNames: calendarNames, options: options)
    }

    /// The clashes `calendar(options:)` would report: for a test, so an update of this package that adds an argument
    /// name an app's option uses fails the app's tests, not a user's chat.
    public static func validate(calendar options: CalendarOptions) -> [OptionProblem] { options.problems() }

    /// Reminders. `listNames`: the user's lists, as for `calendar`.
    public static func reminders(listNames: [String]? = nil, options: ReminderOptions = .standard) -> any ToolPlugin {
        RemindersPlugin(listNames: listNames, options: options)
    }

    /// The clashes `reminders(options:)` would report, for a test.
    public static func validate(reminders options: ReminderOptions) -> [OptionProblem] { options.problems() }

    /// Contacts. An option's `keys` join every contact fetch while this plug-in is in use.
    public static func contacts(options: ContactOptions = .standard) -> any ToolPlugin { ContactsPlugin(options: options) }

    /// The clashes `contacts(options:)` would report, for a test.
    public static func validate(contacts options: ContactOptions) -> [OptionProblem] { options.problems() }
    public static func weather() -> any ToolPlugin { WeatherPlugin() }
    public static func clock() -> any ToolPlugin { ClockPlugin() }
    public static func location() -> any ToolPlugin { LocationPlugin() }

    /// All six, in the order Core's standard set has them.
    public static func all() -> [any ToolPlugin] {
        [clock(), weather(), calendar(), reminders(), contacts(), location()]
    }

    /// A chat's standard plug-ins with these six in place of Core's 3.0 ones: Core's `ChatPlugins.standard` with
    /// `connectors: all()`. The arguments are that function's.
    public static func standard(files: URL, workspaces: [Workspace], defaultWorkspace: String?, filesPlugin: Bool,
                                readsImages: Bool, looker: (any ImageLooking)? = nil) -> [any ToolPlugin] {
        ChatPlugins.standard(files: files, workspaces: workspaces, defaultWorkspace: defaultWorkspace, filesPlugin: filesPlugin,
                             readsImages: readsImages, looker: looker, connectors: all())
    }
}

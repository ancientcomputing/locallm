import LocalLMLabSDKCore
@testable import LocalLMLabSDKTools

// Core keeps its 3.0 connectors, frozen, under the same names this package uses internally. With both
// modules imported for testing, a name means this package's copy; a test that means Core's says `LocalLMLabSDKCore.`.

typealias CalendarAccess = LocalLMLabSDKTools.CalendarAccess
typealias RemindersAccess = LocalLMLabSDKTools.RemindersAccess
typealias ContactsAccess = LocalLMLabSDKTools.ContactsAccess
typealias LocationAccess = LocalLMLabSDKTools.LocationAccess
typealias ClockPlugin = LocalLMLabSDKTools.ClockPlugin
typealias WeatherPlugin = LocalLMLabSDKTools.WeatherPlugin
typealias CalendarPlugin = LocalLMLabSDKTools.CalendarPlugin
typealias RemindersPlugin = LocalLMLabSDKTools.RemindersPlugin
typealias ContactsPlugin = LocalLMLabSDKTools.ContactsPlugin
typealias LocationPlugin = LocalLMLabSDKTools.LocationPlugin
typealias GetUpcomingEventsTool = LocalLMLabSDKTools.GetUpcomingEventsTool
typealias AddCalendarEventTool = LocalLMLabSDKTools.AddCalendarEventTool
typealias UpdateCalendarEventTool = LocalLMLabSDKTools.UpdateCalendarEventTool
typealias DeleteCalendarEventTool = LocalLMLabSDKTools.DeleteCalendarEventTool
typealias GetUpcomingRemindersTool = LocalLMLabSDKTools.GetUpcomingRemindersTool
typealias AddReminderTool = LocalLMLabSDKTools.AddReminderTool
typealias UpdateReminderTool = LocalLMLabSDKTools.UpdateReminderTool
typealias DeleteReminderTool = LocalLMLabSDKTools.DeleteReminderTool
typealias SearchContactsTool = LocalLMLabSDKTools.SearchContactsTool
typealias ListContactsTool = LocalLMLabSDKTools.ListContactsTool
typealias AddContactTool = LocalLMLabSDKTools.AddContactTool
typealias UpdateContactTool = LocalLMLabSDKTools.UpdateContactTool
typealias DeleteContactTool = LocalLMLabSDKTools.DeleteContactTool
typealias ClockTool = LocalLMLabSDKTools.ClockTool
typealias WeatherTool = LocalLMLabSDKTools.WeatherTool
typealias GetCurrentLocationTool = LocalLMLabSDKTools.GetCurrentLocationTool
typealias SearchWindow = LocalLMLabSDKTools.SearchWindow
typealias ToolStatusTexts = LocalLMLabSDKTools.ToolStatusTexts

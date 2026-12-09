import Foundation
import FoundationModels
import Testing
import LocalLMLabSDKCore
@testable import LocalLMLabSDKTools

// The open tools package as an app uses it (§7.14): the SDK infrastructure from Core, the tools from here.

@Test func everyToolGivesItsOwnWords() {
    for plugin in SystemTools.all() {
        for groups in [Set<String>(), Set(plugin.optionGroups.map(\.id))] {
            for tool in plugin.makeTools(groups: groups) {
                let text = (tool as? any ToolStatusTextProviding)?.statusText(for: nil)
                #expect(text != nil && text?.done.isEmpty == false, "\(plugin.displayName) \(tool.name)")
            }
        }
    }
}

@Test func theSameIdsAndToolNamesAsCoresFrozenOnes() {
    let frozen: [any ToolPlugin] = [LocalLMLabSDKCore.ClockPlugin(), LocalLMLabSDKCore.WeatherPlugin(), LocalLMLabSDKCore.CalendarPlugin(),
                                    LocalLMLabSDKCore.RemindersPlugin(listNames: []), LocalLMLabSDKCore.ContactsPlugin(), LocalLMLabSDKCore.LocationPlugin()]
    let open = SystemTools.all()
    #expect(open.map(\.id) == frozen.map(\.id))
    for (a, b) in zip(open, frozen) { #expect(a.makeTools().map(\.name) == b.makeTools().map(\.name), "\(a.id)") }
    // Core's are frozen with no groups; these have them.
    #expect(frozen.allSatisfy { $0.optionGroups.isEmpty })
    #expect(open.filter { !$0.optionGroups.isEmpty }.map(\.displayName) == ["Weather", "Calendar", "Reminders", "Contacts"])
}

@Test func theStandardSetUsesTheseConnectors() {
    let files = FileManager.default.temporaryDirectory
    let plugins = SystemTools.standard(files: files, workspaces: [], defaultWorkspace: nil, filesPlugin: false, readsImages: false)
    #expect(plugins.map(\.id) == ChatPlugins.standard(files: files, workspaces: [], defaultWorkspace: nil, filesPlugin: false, readsImages: false).map(\.id))
    #expect(plugins.first { $0.id == "locallmlab.calendar" }?.optionGroups.isEmpty == false)
}

@Test func theConnectorsChangesNameTheirTargets() {
    let calendar = CalendarEventTools(groups: [], writableCalendars: [], allCalendars: []).tools()
    let reminders = ReminderTools(groups: [], writableLists: [], allLists: []).tools()
    let contacts = ContactTools(groups: []).tools()
    for name in ["updateCalendarEvent", "deleteCalendarEvent", "updateReminder", "deleteReminder", "updateContact", "deleteContact"] {
        let tool = (calendar + reminders + contacts).first { $0.name == name }
        #expect(tool is any TargetResolvingTool, "\(name)")
    }
    // A grouped tool without a resolver (a listing) names none.
    #expect((calendar.first { $0.name == "getUpcomingEvents" } as? GroupedTool)?.resolve == nil)
}

// The reopen tests (a chat gets back its groups from its earlier calls) use Core's internals, so they stay in the
// SDK's own repository, where Core is built from source.

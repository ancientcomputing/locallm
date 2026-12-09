import EventKit
import Foundation
import FoundationModels
import Testing
import LocalLMLabSDKCore
@testable import LocalLMLabSDKTools

// Reminders' option groups. The requests are the made-up Reminders set (examples/tool-matcher-eval
// Fixtures/system-requests.json), each with the groups its call needs.

private let reminderRequests: [(String, Set<String>)] = [
    ("What are my reminders?", []),
    ("Do I have a reminder about the passport?", []),
    ("What's on my Groceries list?", ["list"]),
    ("Remind me to call the bank tomorrow at 10.", []),
    ("Remind me to water the plants.", []),
    ("Add milk to my Groceries list.", ["list"]),
    ("Add eggs, bread and coffee to Groceries.", ["list"]),
    ("Remind me to file taxes, it's urgent.", ["priority"]),
    ("Add a high priority reminder to send the contract by Friday.", ["priority"]),
    ("Remind me to take out the trash every Monday night at 8.", ["repeat"]),
    ("Remind me to pay rent on the 1st of every month.", ["repeat"]),
    ("Remind me about the dentist on Thursday at 3 and also the day before.", ["alerts"]),
    ("Remind me to read https://example.com/article tonight at 9.", ["details"]),
    ("Remind me to buy a gift for Alex, note: she likes ceramics.", ["details"]),
    ("Add 'book flights' to my Travel list, high priority, due next Friday.", ["list", "priority"]),
    ("Remind me to stretch every weekday at 3pm until December 31.", ["repeat"]),
    ("Move 'call the bank' to Friday.", []),
    ("Mark 'water the plants' as done.", []),
    ("Make the tax reminder high priority.", ["priority"]),
    ("Move 'book flights' to my Work list.", ["list"]),
    ("Make the trash reminder repeat every week.", ["repeat"]),
    ("Add a note to the gift reminder: size medium.", ["details"]),
    ("Add an alert a day before the rent reminder.", ["alerts"]),
    ("What's due today on my Work list?", ["list"]),
    ("Clear everything I've completed on Groceries.", ["list"]),
]

private let lists = ["Groceries", "Travel", "Work", "Reminders"]

private func picked(_ text: String, names: [String] = lists) -> Set<String> {
    Set(ReminderGroups.all(listNames: names).filter { $0.isPicked(by: text) }.map(\.id))
}

@Test func remindersGroupsArePickedForEveryRequestThatNeedsThem() {
    for (request, needed) in reminderRequests {
        #expect(needed.isSubset(of: picked(request)), "\(request): picked \(picked(request).sorted())")
    }
    // "Remind me" alone isn't an alert, and plain requests stay plain.
    #expect(picked("Remind me to call the bank tomorrow at 10.").isEmpty)
    #expect(picked("Mark 'water the plants' as done.").isEmpty)
    // A list's own name picks the list group without "list" after it, as the list spells it.
    #expect(picked("Add eggs to Groceries").contains("list"))
}

/// The schema's argument names, from its JSON.
private func arguments(_ tool: any Tool) throws -> Set<String> {
    let data = try JSONEncoder().encode(tool.parameters)
    let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    return Set(((object?["properties"] as? [String: Any]) ?? [:]).keys)
}

private func tools(_ groups: Set<String>) -> [String: any Tool] {
    let made = ReminderTools(groups: groups, writableLists: ["Groceries", "Work"], allLists: ["Groceries", "Work", "Shared"]).tools()
    return Dictionary(uniqueKeysWithValues: made.map { ($0.name, $0) })
}

private let allGroups = Set(ReminderGroups.all(listNames: []).map(\.id))

@Test func remindersCoreKeepsItsToolNamesAndArguments() throws {
    let core = tools([])
    #expect(Set(core.keys) == ["getUpcomingReminders", "addReminder", "updateReminder", "deleteReminder"])
    #expect(RemindersPlugin(listNames: []).makeTools().map(\.name) == ["getUpcomingReminders", "addReminder", "updateReminder", "deleteReminder"])
    #expect(try arguments(core["getUpcomingReminders"]!) == ["days", "status", "text"])
    #expect(try arguments(core["addReminder"]!) == ["title", "date", "time"])
    #expect(try arguments(core["updateReminder"]!) == ["title", "currentDate", "newTitle", "newDate", "newTime", "isCompleted"])
    #expect(try arguments(core["deleteReminder"]!) == ["title", "currentDate"])
    // The first sentences, which Apple's tool step reads, are the 3.0 ones.
    #expect(core["getUpcomingReminders"]!.description == GetUpcomingRemindersTool.defaultDescription)
    #expect(core["addReminder"]!.description.hasPrefix("Creates a new Reminder with a title and an optional due date/time."))
    #expect(core["updateReminder"]!.description.hasPrefix("Modifies an existing Reminder — title, due date/time, and/or completion status."))
    #expect(core["deleteReminder"]!.description == DeleteReminderTool.defaultDescription)
    #expect((core["deleteReminder"] as? GroupedTool)?.impact == .destructive)
}

@Test func eachReminderGroupAddsItsArgumentsToItsToolsOnly() throws {
    let all = tools(allGroups)
    #expect(try arguments(all["getUpcomingReminders"]!) == ["days", "status", "text", "lists"])
    #expect(try arguments(all["addReminder"]!) == ["title", "date", "time", "list", "priority", "alertMinutesBefore", "repeat",
                                                   "repeatEvery", "repeatUntil", "notes", "url"])
    #expect(try arguments(all["updateReminder"]!).isSuperset(of: ["list", "priority", "alertMinutesBefore", "repeat", "notes", "url"]))
    #expect(try arguments(all["deleteReminder"]!) == ["title", "currentDate"])
    let priority = tools(["priority"])
    #expect(try arguments(priority["addReminder"]!) == ["title", "date", "time", "priority"])
    #expect(try arguments(priority["getUpcomingReminders"]!) == ["days", "status", "text"])
}

@Test func whatAReminderToolCantDoIsSaidOnlyWhileItsGroupIsAway() {
    let core = tools([])
    #expect(core["addReminder"]!.description.contains("It can't set notes or a link, a priority, an earlier alert or a repeat, or add to a list other than the default"))
    #expect(core["updateReminder"]!.description.contains("It can't change notes or a link, the priority, its alerts, the repeat or the list"))
    // Never possible here, whatever the groups: said on add and update.
    let all = tools(allGroups)
    for name in ["addReminder", "updateReminder"] {
        #expect(!all[name]!.description.contains("can't"))
        #expect(all[name]!.description.contains("Subtasks, tags, flags and alerts by place"))
    }
    let first = all["updateReminder"]!.description.prefix { $0 != "." }
    #expect(first.contains("priority") && first.contains("list") && first.count <= 140, "\(first.count): \(first)")
}

private func options(_ values: [String: MCPValue], update: Bool = false) -> Result<ReminderEdits.Options, ReminderEdits.Failure> {
    ReminderEdits.options(ToolArgumentValues(values: values), groups: allGroups, update: update)
}

private func failure(_ result: Result<ReminderEdits.Options, ReminderEdits.Failure>) -> String? {
    if case .failure(let error) = result { return error.message }
    return nil
}

@Test func aReminderGroupsBadValueIsRefusedBeforeAnythingIsSaved() {
    #expect(failure(options(["priority": .string("very")]))?.contains("high, medium, low or none") == true)
    #expect(failure(options(["url": .string("that article")]))?.contains("full link") == true)
    #expect(failure(options(["repeat": .string("fortnightly")]))?.contains("must be one of") == true)
    #expect(failure(options(["repeatUntil": .string("2026-12-31")]))?.contains("need repeat") == true)
    #expect(failure(options(["alertMinutesBefore": .array([.number(1e300)])]))?.contains("at most 10 alerts") == true)

    guard case .success(let good) = options(["priority": .string("High"), "alertMinutesBefore": .array([.number(1440)]),
                                             "repeat": .string("monthly"), "notes": .string("size medium")])
    else { Issue.record("refused"); return }
    #expect(good.priority == 1)
    #expect(good.alerts == [1440])
    #expect(good.repeating.repeats == "monthly")
    #expect(good.notes == "size medium")
    if case .success(let change) = options(["notes": .string(""), "repeat": .string("none")], update: true) {
        #expect(change.notes == "" && change.repeating.repeats == "none")
    }
    #expect(ReminderGroups.priorities == ["high": 1, "medium": 5, "low": 9, "none": 0])
}

@Test func aReminderListingShowsWhatItsGroupsCanSet() {
    var summary = RemindersAccess.ReminderSummary(calendarItemIdentifier: "1", title: "Pay rent", dueDate: "Dec 1, 2026", list: "Home",
                                                  isCompleted: false, priority: 1, timing: .upcoming)
    summary.repeats = "repeats every month"
    summary.alertMinutes = [1440]
    summary.notes = "the landlord's new account"
    #expect(ReminderEdits.line(summary, groups: []) == "Pay rent — due Dec 1, 2026 (Home)")
    #expect(ReminderEdits.line(summary, groups: allGroups)
        == "Pay rent — due Dec 1, 2026 (Home) [priority high; repeats every month; alerts 1440 min before; notes \"the landlord's new account\"]")
}

@Test func aReminderCallsBadValueIsRefusedBeforeRemindersIsTouched() async throws {
    let add = tools(allGroups)["addReminder"] as! GroupedTool
    let noTime = await add.run(ToolArgumentValues(values: ["title": .string("Dentist"), "date": .string("2026-11-12"),
                                                         "alertMinutesBefore": .array([.number(1440)])]))
    #expect(noTime.contains("needs a due time"))
    let badList = await add.run(ToolArgumentValues(values: ["title": .string("Milk"), "priority": .string("someday")]))
    #expect(badList.contains("high, medium, low or none"))
}

/// "Which reminder lists do I have?" picks the list group, and its listing promises every list's name.
@Test func theReminderListingNamesEveryList() {
    #expect(picked("Which reminder lists do I have?").contains("list"))
    #expect(tools(["list"])["getUpcomingReminders"]!.description.hasSuffix("It ends with the names of all the user's reminder lists, empty ones too."))
    #expect(tools([])["getUpcomingReminders"]!.description == GetUpcomingRemindersTool.defaultDescription)
}

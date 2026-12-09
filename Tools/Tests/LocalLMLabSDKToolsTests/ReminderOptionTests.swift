import EventKit
import Foundation
import FoundationModels
import Testing
import LocalLMLabSDKCore
@testable import LocalLMLabSDKTools

// A developer's option on Reminders: a project code kept in the notes in a fixed form.

private let projectCode = ReminderOption(
    id: "acme.project",
    tools: [.add, .update],
    arguments: [.string("project", "The project code, e.g. \"PX-12\".")],
    triggers: [#"\b[A-Z]{2,4}-\d+\b"#, #"(?i)\bproject\b"#],
    apply: { values, reminder in
        let kept = (reminder.notes ?? "").split(separator: "\n").filter { !$0.hasPrefix("Project: ") }.joined(separator: "\n")
        switch values.change("project") {
        case .keep: return
        case .remove: reminder.notes = kept.isEmpty ? nil : kept
        case .set(let code):
            guard code.range(of: #"^[A-Z]{2,4}-\d+$"#, options: .regularExpression) != nil else {
                throw OptionError("project must look like \"PX-12\".")
            }
            reminder.notes = ([kept, "Project: \(code)"].filter { !$0.isEmpty }).joined(separator: "\n")
        }
    },
    describe: { reminder in
        reminder.notes?.split(separator: "\n").first { $0.hasPrefix("Project: ") }.map { "project \($0.dropFirst(9))" }
    })

private func arguments(_ tool: any Tool) throws -> Set<String> {
    let data = try JSONEncoder().encode(tool.parameters)
    let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    return Set(((object?["properties"] as? [String: Any]) ?? [:]).keys)
}

@Test func aReminderOptionIsPickedAndAddsItsArgument() throws {
    let plugin = SystemTools.reminders(listNames: [], options: .standard.adding(projectCode))
    let group = try #require(plugin.optionGroups.first { $0.id == "acme.project" })
    #expect(group.isPicked(by: "Remind me to file the PX-12 report Friday"))
    let add = try #require(plugin.makeTools(groups: ["acme.project"]).first { $0.name == "addReminder" })
    #expect(try arguments(add).contains("project"))
    #expect(SystemTools.validate(reminders: .standard.adding(projectCode)).isEmpty)
    let clash = ReminderOption(id: "acme.notes", tools: [.add], arguments: [.string("notes", "Notes.")], triggers: ["x"])
    #expect(SystemTools.validate(reminders: .standard.adding(clash)).first?.argument == "notes")
    #expect(SystemTools.validate(reminders: .standard.removing(.details).adding(clash)).isEmpty)
}

@Test func aReminderOptionSetsAndShowsItsValue() {
    let reminder = EKReminder(eventStore: SystemPermissions.remindersStore)
    reminder.notes = "bring the slides"
    #expect(ReminderEdits.applyExtras([projectCode], ToolArgumentValues(values: ["project": .string("PX-12")]), to: reminder) == nil)
    #expect(reminder.notes == "bring the slides\nProject: PX-12")
    #expect(projectCode.describe?(reminder) == "project PX-12")
    #expect(ReminderEdits.applyExtras([projectCode], ToolArgumentValues(values: ["project": .string("twelve")]), to: reminder)
        == "Error: project must look like \"PX-12\".")
    #expect(ReminderEdits.applyExtras([projectCode], ToolArgumentValues(values: ["project": .string("")]), to: reminder) == nil)
    #expect(reminder.notes == "bring the slides")
    var summary = RemindersAccess.ReminderSummary(calendarItemIdentifier: "1", title: "File report", dueDate: nil, list: "Work",
                                                  isCompleted: false, priority: 0, timing: .noDueDate)
    summary.extras = ["project PX-12"]
    #expect(ReminderEdits.line(summary, groups: []) == "File report — no due date (Work) [project PX-12]")
}

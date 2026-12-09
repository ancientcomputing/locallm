import Contacts
import EventKit
import Foundation
import LocalLMLabSDKCore
import LocalLMLabSDKTools

// Three options, one per app: each adds a field to the built-in add and change tools without forking them. Copy one
// as a starting point for your own.

/// A video-call link on events, stored in the event's URL. It stands in for the built-in Details group, which the app
/// removes, so the tools don't say "It can't set notes or a link" while this option is in the conversation.
let videoLink = CalendarOption(
    id: "example.videoLink",
    tools: [.add, .update],
    arguments: [.string("videoLink", "A video call link, e.g. \"https://meet.example.com/abc\".")],
    triggers: [#"(?i)\b(zoom|meet link|teams|video (call|link))\b"#],
    covers: [.details],
    apply: { values, event in
        switch values.change("videoLink") {
        case .keep: break
        case .remove: event.url = nil
        case .set(let link):
            guard let url = URL(string: link), url.scheme?.hasPrefix("http") == true else {
                throw OptionError("videoLink must be a full link, such as \"https://meet.example.com/abc\".")
            }
            event.url = url
        }
    },
    describe: { event in event.url.map { "video call \($0.absoluteString)" } })

/// A project code on reminders, kept in the notes as "Project: PX-12" so the Reminders app shows it and a search finds it.
let projectCode = ReminderOption(
    id: "example.project",
    tools: [.add, .update],
    arguments: [.string("project", "The project code the user gives, e.g. \"PX-12\".")],
    triggers: [#"\b[A-Z]{2,4}-\d+\b"#, #"(?i)\bproject\b"#],
    apply: { values, reminder in
        let others = (reminder.notes ?? "").split(separator: "\n").filter { !$0.hasPrefix("Project: ") }.joined(separator: "\n")
        switch values.change("project") {
        case .keep: return
        case .remove: reminder.notes = others.isEmpty ? nil : others
        case .set(let code):
            guard code.range(of: #"^[A-Z]{2,4}-\d+$"#, options: .regularExpression) != nil else {
                throw OptionError("project must look like \"PX-12\".")
            }
            reminder.notes = [others, "Project: \(code)"].filter { !$0.isEmpty }.joined(separator: "\n")
        }
    },
    describe: { reminder in
        reminder.notes?.split(separator: "\n").first { $0.hasPrefix("Project: ") }.map { "project \($0.dropFirst(9))" }
    })

/// Work contacts: "add my colleague Sam, 415-555-0199" saves the numbers and emails under "work" instead of the
/// built-in default ("main" for phones, "home" for emails). It reads and writes only the phone and email fields,
/// which the built-in tools fetch already, so it declares no extra keys.
let workContact = ContactOption(
    id: "example.workContact",
    tools: [.add, .update],
    arguments: [.bool("workContact", "True when the user says this person is a colleague, coworker, client or work contact.")],
    triggers: [#"(?i)\b(colleague|coworker|co-worker|client|work contact|from work)\b"#],
    apply: { values, contact in
        guard values.bool("workContact") == true else { return }
        contact.phoneNumbers = contact.phoneNumbers.map { $0.settingLabel(CNLabelWork) }
        contact.emailAddresses = contact.emailAddresses.map { $0.settingLabel(CNLabelWork) }
    })

/// The plug-ins the app offers: the built-in six with these options, and one of its own.
func examplePlugins() -> [any ToolPlugin] {
    [SystemTools.calendar(options: .standard.removing(.details).adding(videoLink)),
     SystemTools.reminders(options: .standard.adding(projectCode)),
     SystemTools.contacts(options: .standard.adding(workContact)),
     SystemTools.clock(),
     FreeTimePlugin()]
}

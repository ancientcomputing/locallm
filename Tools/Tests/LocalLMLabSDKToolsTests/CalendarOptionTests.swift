import EventKit
import Foundation
import FoundationModels
import Testing
import LocalLMLabSDKCore
@testable import LocalLMLabSDKTools

// A developer's option on Calendar, and ours removed or covered.

private let videoLink = CalendarOption(
    id: "acme.videoLink",
    tools: [.add, .update],
    arguments: [.string("videoLink", "A video call link, e.g. \"https://meet.example.com/abc\".")],
    triggers: [#"(?i)\b(zoom|meet link|video call)\b"#],
    covers: [.details],
    apply: { values, event in
        switch values.change("videoLink") {
        case .keep: break
        case .remove: event.url = nil
        case .set(let link):
            guard let url = URL(string: link), url.scheme != nil else { throw OptionError("videoLink must be a full link.") }
            event.url = url
        }
    },
    describe: { event in event.url.map { "video call \($0.absoluteString)" } })

/// The schema's argument names, from its JSON.
private func arguments(_ tool: any Tool) throws -> Set<String> {
    let data = try JSONEncoder().encode(tool.parameters)
    let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    return Set(((object?["properties"] as? [String: Any]) ?? [:]).keys)
}

private func tools(_ plugin: any ToolPlugin, _ groups: Set<String>) -> [String: any Tool] {
    Dictionary(uniqueKeysWithValues: plugin.makeTools(groups: groups).map { ($0.name, $0) })
}

@Test func anOptionIsPickedByItsWordsAndAddsItsArgument() throws {
    let plugin = SystemTools.calendar(calendarNames: [], options: .standard.adding(videoLink))
    let group = try #require(plugin.optionGroups.first { $0.id == "acme.videoLink" })
    #expect(group.tools == ["addCalendarEvent", "updateCalendarEvent"])
    #expect(group.isPicked(by: "Add a video call with Chris on Thursday at 11"))
    #expect(!group.isPicked(by: "Add lunch on Friday"))
    let picked = tools(plugin, ["acme.videoLink"])
    #expect(try arguments(picked["addCalendarEvent"]!).contains("videoLink"))
    #expect(try arguments(picked["getUpcomingEvents"]!) == ["days", "from", "text"])
    #expect(try !arguments(tools(plugin, [])["addCalendarEvent"]!).contains("videoLink"))  // not until picked
}

@Test func onAChangeTheSDKSaysHowToRemoveIt() throws {
    let plugin = SystemTools.calendar(calendarNames: [], options: .standard.adding(videoLink))
    let update = try #require(tools(plugin, ["acme.videoLink"])["updateCalendarEvent"])
    let data = try JSONEncoder().encode(update.parameters)
    let properties = (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["properties"] as? [String: Any]
    let text = (properties?["videoLink"] as? [String: Any])?["description"] as? String
    #expect(text?.hasSuffix("An empty string removes it; omit to keep it.") == true)
}

@Test func keepRemoveOrSet() {
    let values = ToolArgumentValues(values: ["a": .string(""), "b": .string(" https://x.example "), "c": .array([])])
    if case .keep = values.change("missing") {} else { Issue.record("not keep") }
    if case .remove = values.change("a") {} else { Issue.record("not remove") }
    if case .set(let link) = values.change("b") { #expect(link == "https://x.example") } else { Issue.record("not set") }
    if case .remove = values.changeList("c") {} else { Issue.record("an empty list isn't remove") }
}

@Test func removingOursTakesItsArgumentsAndWords() throws {
    let plugin = SystemTools.calendar(calendarNames: [], options: .standard.removing(.timeZone, .repeats))
    #expect(!plugin.optionGroups.contains { $0.id == "timeZone" || $0.id == "repeat" })
    let all = tools(plugin, Set(CalendarGroup.allCases.map(\.rawValue)))
    let add = try arguments(all["addCalendarEvent"]!)
    #expect(!add.contains("timeZone") && !add.contains("repeat") && add.contains("location"))
    #expect(all["addCalendarEvent"]!.description.contains("a repeat or another time zone"))  // said, as when not picked
}

@Test func anOptionThatCoversOursQuietsItsCantLine() {
    let plugin = SystemTools.calendar(calendarNames: [], options: .standard.removing(.details).adding(videoLink))
    #expect(tools(plugin, [])["addCalendarEvent"]!.description.contains("notes or a link"))
    #expect(!tools(plugin, ["acme.videoLink"])["addCalendarEvent"]!.description.contains("notes or a link"))
}

@Test func anOptionCanRaiseACallsRating() throws {
    let wipe = CalendarOption(id: "acme.wipeNotes", tools: [.update], arguments: [.bool("wipeNotes", "Clears the notes.")],
                              triggers: ["wipe"], impact: .destructive)
    let plugin = SystemTools.calendar(calendarNames: [], options: .standard.adding(wipe))
    #expect((tools(plugin, ["acme.wipeNotes"])["updateCalendarEvent"] as? GroupedTool)?.impact == .destructive)
    #expect((tools(plugin, [])["updateCalendarEvent"] as? GroupedTool)?.impact == .mutate)
}

@Test func clashesAreFoundBeforeTheAppShips() {
    let clash = CalendarOption(id: "acme.link", tools: [.add], arguments: [.string("url", "A link.")], triggers: ["link"])
    #expect(SystemTools.validate(calendar: .standard.adding(clash)) == [
        OptionProblem(argument: "url", option: "acme.link", clashesWith: "Calendar's addCalendarEvent")])
    // With our details removed, the name is free.
    #expect(SystemTools.validate(calendar: .standard.removing(.details).adding(clash)).isEmpty)
    let twice = CalendarOption(id: "acme.other", tools: [.add], arguments: [.string("videoLink", "Another.")], triggers: ["x"])
    #expect(SystemTools.validate(calendar: .standard.adding(videoLink, twice)).map(\.clashesWith) == ["acme.videoLink"])
    #expect(SystemTools.validate(calendar: .standard.adding(videoLink)).isEmpty)
}

@Test func anOptionsLineAndErrorReachTheModel() {
    let event = EKEvent(eventStore: SystemPermissions.calendarStore)
    event.title = "Call"
    event.startDate = Date(timeIntervalSince1970: 1_794_000_000)
    event.endDate = event.startDate.addingTimeInterval(1800)
    event.url = URL(string: "https://meet.example.com/abc")
    #expect(CalendarEdits.line(event, groups: [], describers: [videoLink]).hasSuffix("[video call https://meet.example.com/abc]"))
    let refused = CalendarEdits.applyExtras([videoLink], ToolArgumentValues(values: ["videoLink": .string("not a link")]), to: event)
    #expect(refused == "Error: videoLink must be a full link.")
    #expect(CalendarEdits.applyExtras([videoLink], ToolArgumentValues(values: ["videoLink": .string("")]), to: event) == nil)
    #expect(event.url == nil)  // removed
}

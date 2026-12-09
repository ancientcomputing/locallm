import EventKit
import Foundation
import FoundationModels
import Testing
import LocalLMLabSDKCore
@testable import LocalLMLabSDKTools

// Calendar's option groups. The requests are the made-up Calendar set (examples/tool-matcher-eval
// Fixtures/system-requests.json), each with the groups its call needs.

private let calendarRequests: [(String, Set<String>)] = [
    ("When is my dentist appointment?", []),
    ("What's on my Work calendar on Friday?", ["calendar"]),
    ("Add lunch with Sam on Friday at 12:30.", []),
    ("Put a 30-minute call with Dana tomorrow at 9.", []),
    ("Add dinner at Zuni Café on Friday at 7pm.", ["place"]),
    ("Schedule a haircut at 14 Valencia Street next Wednesday at 4.", ["place"]),
    ("Mom is visiting on December 12th, add it as an all-day event.", ["allDay"]),
    ("Block out November 20 to 22 for the conference.", ["allDay"]),
    ("Add a team sync to my Work calendar Monday at 10.", ["calendar"]),
    ("Add yoga every Tuesday at 6pm.", ["repeat"]),
    ("Add a weekly standup on weekdays at 9:15 until the end of the year.", ["repeat"]),
    ("Add Alex's birthday on March 3, repeating every year, all day.", ["repeat", "allDay"]),
    ("Book a flight check-in reminder event Thursday at 8am and alert me an hour before.", ["alerts"]),
    ("Add the design review Friday at 2 with a 15 minute alert.", ["alerts"]),
    ("Add a call with the Tokyo office Wednesday at 9am Tokyo time.", ["timeZone"]),
    ("Add a video call with Chris Thursday at 11, the link is https://meet.example.com/abc-def.", ["details"]),
    ("Add a planning session Friday at 3 with the note 'bring the Q4 numbers'.", ["details"]),
    ("Add a monthly book club at Green Apple Books on the first Thursday at 7, remind me a day before.", ["repeat", "place", "alerts"]),
    ("Move my lunch with Sam to 1pm.", []),
    ("Change the dinner on Friday to be at Nopa instead.", ["place"]),
    ("Move the standup to my Work calendar.", ["calendar"]),
    ("Move my weekly yoga to 7pm from now on.", ["repeat"]),
    ("Make the book club repeat every two weeks instead.", ["repeat"]),
    ("Add a 30 minute alert to the design review.", ["alerts"]),
    ("Add the meeting link https://meet.example.com/xyz to Thursday's call.", ["details"]),
    ("Make Friday's offsite an all-day event.", ["allDay"]),
    ("Stop the weekly standup after this week.", ["repeat"]),
]

private func picked(_ text: String, names: [String] = []) -> Set<String> {
    Set(CalendarGroups.all(calendarNames: names).filter { $0.isPicked(by: text) }.map(\.id))
}

@Test func calendarsGroupsArePickedForEveryRequestThatNeedsThem() {
    for (request, needed) in calendarRequests {
        #expect(needed.isSubset(of: picked(request)), "\(request): picked \(picked(request).sorted())")
    }
    // Plain requests stay plain: times aren't places, and "9 to 5" isn't asked here.
    #expect(picked("Add lunch with Sam on Friday at 12:30.").isEmpty)
    #expect(picked("Move my 1pm to 3pm.").isEmpty)
    #expect(picked("What's on my calendar this week?").isEmpty)
    // A calendar's own name picks the calendar group, in any case.
    #expect(picked("Add it to the family calendar", names: ["Family"]).contains("calendar"))
}

/// The schema's argument names, from its JSON.
private func arguments(_ tool: any Tool) throws -> Set<String> {
    let data = try JSONEncoder().encode(tool.parameters)
    let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    return Set(((object?["properties"] as? [String: Any]) ?? [:]).keys)
}

private func tools(_ groups: Set<String>) -> [String: any Tool] {
    let made = CalendarEventTools(groups: groups, writableCalendars: ["Home", "Work"], allCalendars: ["Home", "Work", "Holidays"]).tools()
    return Dictionary(uniqueKeysWithValues: made.map { ($0.name, $0) })
}

@Test func calendarsCoreKeepsItsToolNamesAndArguments() throws {
    let core = tools([])
    #expect(Set(core.keys) == ["getUpcomingEvents", "addCalendarEvent", "updateCalendarEvent", "deleteCalendarEvent"])
    #expect(CalendarPlugin(calendarNames: []).makeTools().map(\.name) == ["getUpcomingEvents", "addCalendarEvent", "updateCalendarEvent", "deleteCalendarEvent"])
    #expect(try arguments(core["getUpcomingEvents"]!) == ["days", "from", "text"])
    #expect(try arguments(core["addCalendarEvent"]!) == ["title", "date", "time", "durationMinutes"])
    #expect(try arguments(core["updateCalendarEvent"]!) == ["title", "currentDate", "currentTime", "newTitle", "newDate", "newTime",
                                                                "durationMinutes"])
    #expect(try arguments(core["deleteCalendarEvent"]!) == ["title", "currentDate", "currentTime"])
    // The first sentences, which Apple's tool step reads, are the 3.0 ones.
    #expect(core["getUpcomingEvents"]!.description == GetUpcomingEventsTool.defaultDescription)
    #expect(core["addCalendarEvent"]!.description.hasPrefix("Creates a quick Calendar event with a title, date, time, and duration."))
    #expect(core["updateCalendarEvent"]!.description.hasPrefix("Modifies an existing Calendar event"))
}

@Test func eachGroupAddsItsArgumentsToItsToolsOnly() throws {
    let all = tools(Set(CalendarGroups.all(calendarNames: []).map(\.id)))
    #expect(try arguments(all["getUpcomingEvents"]!) == ["days", "from", "text", "calendars"])
    #expect(try arguments(all["addCalendarEvent"]!) == ["title", "date", "time", "durationMinutes", "allDay", "lastDay", "location",
                                                        "calendar", "alertMinutesBefore", "repeat", "repeatEvery", "repeatUntil",
                                                        "notes", "url", "timeZone"])
    #expect(try arguments(all["updateCalendarEvent"]!).isSuperset(of: ["location", "applyTo", "repeat", "timeZone"]))
    #expect(try arguments(all["deleteCalendarEvent"]!) == ["title", "currentDate", "currentTime", "applyTo"])
    // One group: one tool's worth of arguments, nothing else.
    let place = tools(["place"])
    #expect(try arguments(place["addCalendarEvent"]!) == ["title", "date", "time", "durationMinutes", "location"])
    #expect(try arguments(place["getUpcomingEvents"]!) == ["days", "from", "text"])
}

@Test func whatAToolCantDoIsSaidOnlyWhileItsGroupIsAway() {
    let core = tools([])
    let add = core["addCalendarEvent"]!.description
    #expect(add.contains("It can't set a place, notes or a link, alerts, a repeat, an all-day event or another time zone, or add to a calendar other than the default"))
    #expect(core["updateCalendarEvent"]!.description.contains("and for a repeating event it changes only the one on currentDate"))
    #expect(core["deleteCalendarEvent"]!.description.contains("it deletes only the one on that date"))

    let all = tools(Set(CalendarGroups.all(calendarNames: []).map(\.id)))
    #expect(!all["addCalendarEvent"]!.description.contains("can't"))
    #expect(all["addCalendarEvent"]!.description.contains("No invitees are added"))  // Apple's frameworks can't invite
    #expect(!all["updateCalendarEvent"]!.description.contains("can't"))
    // What a change can set is in the first sentence, which Apple's tool step reads (at most 140 characters).
    let first = all["updateCalendarEvent"]!.description.prefix { $0 != "." }
    #expect(first.contains("alerts") && first.contains("place") && first.count <= 140, "\(first.count): \(first)")
    #expect(all["deleteCalendarEvent"]!.description.contains("applyTo"))

    let place = tools(["place", "calendar"])["addCalendarEvent"]!.description
    #expect(place.contains("It can't set notes or a link, alerts") && !place.contains("a place") && !place.contains("other than the default"))
    #expect(CalendarEventTools.cantSentence("set", [], "add to a calendar other than the default") == "It can't add to a calendar other than the default")
    #expect(CalendarEventTools.cantSentence("change", [], "for a repeating event it changes only the one on currentDate", joiner: ", and ")
        == "For a repeating event it changes only the one on currentDate")
    #expect(CalendarEventTools.cantSentence("set", [], nil) == nil)
}

private func options(_ values: [String: MCPValue], update: Bool = false) -> Result<CalendarEdits.Options, CalendarEdits.Failure> {
    CalendarEdits.options(ToolArgumentValues(values: values), groups: Set(CalendarGroups.all(calendarNames: []).map(\.id)), update: update)
}

private func failure(_ result: Result<CalendarEdits.Options, CalendarEdits.Failure>) -> String? {
    if case .failure(let error) = result { return error.message }
    return nil
}

@Test func aGroupsBadValueIsRefusedBeforeAnythingIsSaved() {
    #expect(failure(options(["timeZone": .string("Mars/Olympus")]))?.contains("unknown time zone") == true)
    #expect(failure(options(["url": .string("meet link")]))?.contains("full link") == true)
    #expect(failure(options(["repeat": .string("fortnightly")]))?.contains("must be one of") == true)
    #expect(failure(options(["repeat": .string("none")]))?.contains("must be one of") == true)  // none is for changes
    #expect(failure(options(["repeat": .string("none")], update: true)) == nil)
    #expect(failure(options(["repeat": .string("weekly"), "repeatEvery": .number(0)]))?.contains("between 1 and 99") == true)
    #expect(failure(options(["repeatUntil": .string("2026-12-31")]))?.contains("need repeat") == true)
    #expect(failure(options(["alertMinutesBefore": .array([.number(-5)])]))?.contains("at most 10 alerts") == true)
    #expect(failure(options(["alertMinutesBefore": .array([.number(1e300)])]))?.contains("at most 10 alerts") == true)  // not a crash
    #expect(failure(options(["lastDay": .string("soon")]))?.contains("lastDay") == true)

    guard case .success(let good) = options(["timeZone": .string("Asia/Tokyo"), "alertMinutesBefore": .array([.number(15), .number(1440)]),
                                             "repeat": .string("weekly"), "applyTo": .string("futureEvents"), "location": .string("Zuni")])
    else { Issue.record("refused"); return }
    #expect(good.timeZone?.identifier == "Asia/Tokyo")
    #expect(good.alerts == [15, 1440])
    #expect(good.span == .futureEvents)
    #expect(good.location == "Zuni")
    // On a change, an empty string removes; on an add, it's not given.
    if case .success(let change) = options(["location": .string(""), "notes": .string("")], update: true) {
        #expect(change.location == "" && change.notes == "")
    }
    if case .success(let new) = options(["location": .string("")]) { #expect(new.location == nil) }
}

@Test func repeatsBecomeTheRulesTheySay() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let firstThursday = calendar.date(from: DateComponents(year: 2026, month: 11, day: 5, hour: 19))!  // a Thursday

    var options = CalendarEdits.Options()
    options.repeats = "monthlyOnWeekday"
    let monthly = try #require(CalendarEdits.rule(options, start: firstThursday, calendar: calendar))
    #expect(monthly.frequency == .monthly)
    #expect(monthly.daysOfTheWeek?.first?.dayOfTheWeek == .thursday && monthly.daysOfTheWeek?.first?.weekNumber == 1)
    #expect(CalendarEdits.describe(monthly).hasPrefix("repeats every month on the first "))

    options.repeats = "weekdays"
    let weekdays = try #require(CalendarEdits.rule(options, start: firstThursday, calendar: calendar))
    #expect(weekdays.frequency == .weekly && weekdays.daysOfTheWeek?.count == 5)
    #expect(CalendarEdits.describe(weekdays) == "repeats on weekdays")

    options.repeats = "weekly"
    options.repeatEvery = 2
    options.repeatUntil = DateComponents(year: 2026, month: 12, day: 31)
    let fortnightly = try #require(CalendarEdits.rule(options, start: firstThursday, calendar: calendar))
    #expect(fortnightly.interval == 2)
    let end = try #require(fortnightly.recurrenceEnd?.endDate)
    #expect(calendar.dateComponents([.year, .month, .day], from: end) == DateComponents(year: 2026, month: 12, day: 31))
    #expect(CalendarEdits.describe(fortnightly).hasPrefix("repeats every 2 weeks until "))

    options.repeats = "none"
    #expect(CalendarEdits.rule(options, start: firstThursday, calendar: calendar) == nil)

    // A change with only an end keeps the rule's days and interval ("stop the standup after this week").
    var ending = CalendarEdits.Options()
    ending.repeatUntil = DateComponents(year: 2026, month: 11, day: 6)
    let ended = CalendarEdits.changed(weekdays, ending, calendar: calendar)
    #expect(ended.frequency == EKRecurrenceFrequency.weekly)
    #expect(ended.daysOfTheWeek?.count == 5 && ended.interval == 1)
    let endDay = try #require(ended.recurrenceEnd?.endDate)
    #expect(calendar.component(.day, from: endDay) == 6)
}

@Test func anAllDayEventCoversItsLastDay() throws {
    let calendar = Calendar(identifier: .gregorian)
    let day = calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!
    guard case .success(let (start, end)) = CalendarEdits.allDaySpan(day, lastDay: DateComponents(year: 2026, month: 11, day: 22), calendar: calendar)
    else { Issue.record("refused"); return }
    #expect(start == day)
    #expect(end == calendar.date(from: DateComponents(year: 2026, month: 11, day: 23)))
    if case .success = CalendarEdits.allDaySpan(day, lastDay: DateComponents(year: 2026, month: 11, day: 19), calendar: calendar) {
        Issue.record("a last day before the first was taken")
    }
}

@Test func aCallsBadValueIsRefusedBeforeTheCalendarIsTouched() async throws {
    let add = tools(["allDay"])["addCalendarEvent"] as! GroupedTool
    let noTime = await add.run(ToolArgumentValues(values: ["title": .string("Movie"), "date": .string("2026-11-02")]))
    #expect(noTime.contains("a time is required, or allDay true"))
    let long = await add.run(ToolArgumentValues(values: ["title": .string("Movie"), "date": .string("2026-11-02"), "time": .string("19:00"),
                                                        "durationMinutes": .number(1e12)]))
    #expect(long.contains("between 1 and 10,080"))
}

/// Two events with one title on a day are told apart by `currentTime`, as with 3.0's tools: the 3.1 tools had lost it
/// while their error still asked for it, and "move the 7am gym one to 6:30am" was refused (grand suite, 2026-11-07).
@Test func twoEventsWithOneTitleAreToldApartByTheirTime() async throws {
    let core = tools([])
    #expect(try arguments(core["updateCalendarEvent"]!).isSuperset(of: try arguments(UpdateCalendarEventTool())))
    for name in ["updateCalendarEvent", "deleteCalendarEvent"] {
        let tool = core[name] as! GroupedTool
        let bad = await tool.run(ToolArgumentValues(values: ["title": .string("Gym"), "currentDate": .string("2026-11-12"),
                                                            "currentTime": .string("6:00 PM"), "newTime": .string("19:00")]))
        #expect(bad.contains("could not parse the given current time"), "\(name): \(bad)")
    }
    #expect(try CalendarEdits.currentTime(ToolArgumentValues(values: ["currentTime": .string("18:00")])).get() == DateComponents(hour: 18, minute: 0))
    #expect(try CalendarEdits.currentTime(ToolArgumentValues(values: [:])).get() == nil)
}

/// A vague change or delete of a repeating event asks which ones, as Calendar does.
@Test func aVagueChangeToARepeatingEventAsksWhichOnes() {
    let event = EKEvent(eventStore: CalendarAccess.store)
    event.title = "Yoga"
    event.startDate = Date()
    event.endDate = Date().addingTimeInterval(3600)
    event.addRecurrenceRule(EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, end: nil))
    let all = Set(CalendarGroups.all(calendarNames: []).map(\.id))
    let vague = ToolArgumentValues(values: ["title": .string("Yoga"), "newTime": .string("19:00")])
    let ask = CalendarEdits.askWhichOnes(event, title: "Yoga", date: "2026-11-10", verb: "change", groups: all, args: vague)
    #expect(ask?.hasPrefix("Nothing was changed: \"Yoga\" repeats every week. Ask the user whether to change just the one on 2026-11-10") == true)
    // Said which: go ahead. Without the Repeat group there's no applyTo to give: go ahead, one occurrence.
    let said = ToolArgumentValues(values: ["title": .string("Yoga"), "applyTo": .string("thisEvent")])
    #expect(CalendarEdits.askWhichOnes(event, title: "Yoga", date: "2026-11-10", verb: "change", groups: all, args: said) == nil)
    #expect(CalendarEdits.askWhichOnes(event, title: "Yoga", date: "2026-11-10", verb: "delete", groups: [], args: vague) == nil)
    // A one-off event never asks.
    let once = EKEvent(eventStore: CalendarAccess.store)
    once.startDate = Date()
    once.endDate = Date()
    #expect(CalendarEdits.askWhichOnes(once, title: "Lunch", date: "2026-11-10", verb: "delete", groups: all, args: vague) == nil)
}

/// "Which calendars do I have?" picks the calendar group, and its listing promises every calendar's name (§7.16).
@Test func theCalendarListingNamesEveryCalendar() {
    #expect(picked("Which calendars do I have?").contains("calendar"))
    #expect(tools(["calendar"])["getUpcomingEvents"]!.description.hasSuffix("It ends with the names of all the user's calendars, empty ones too."))
    #expect(tools([])["getUpcomingEvents"]!.description == GetUpcomingEventsTool.defaultDescription)
}

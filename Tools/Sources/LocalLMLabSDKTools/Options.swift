import Contacts
import EventKit
import Foundation
import FoundationModels
import LocalLMLabSDKCore
import OSLog

// What a developer adds to the tools (an option: arguments, the words that pick it, and the code that
// sets it on the item before it's saved), built from the same pieces as our own option groups.

/// What a change asks of one value: leave it, take it off, or set it.
public enum OptionChange<Value: Sendable>: Sendable {
    case keep
    case remove
    case set(Value)
}

/// One argument an option adds to a tool.
public struct OptionArgument: Sendable {
    public enum Kind: Sendable, Equatable {
        case string, int, bool, strings, ints
        case choice([String])
    }
    public let name: String
    public let description: String
    public let kind: Kind

    public static func string(_ name: String, _ description: String) -> OptionArgument { .init(name: name, description: description, kind: .string) }
    public static func int(_ name: String, _ description: String) -> OptionArgument { .init(name: name, description: description, kind: .int) }
    public static func bool(_ name: String, _ description: String) -> OptionArgument { .init(name: name, description: description, kind: .bool) }
    public static func strings(_ name: String, _ description: String) -> OptionArgument { .init(name: name, description: description, kind: .strings) }
    public static func ints(_ name: String, _ description: String) -> OptionArgument { .init(name: name, description: description, kind: .ints) }
    public static func choice(_ name: String, _ description: String, _ values: [String]) -> OptionArgument {
        .init(name: name, description: description, kind: .choice(values))
    }

    /// Its schema property. On a change, a text or list argument says how to remove it, as ours do.
    func property(change: Bool) -> DynamicGenerationSchema.Property {
        let removal: String = switch kind {
        case .string where change: " An empty string removes it; omit to keep it."
        case .strings where change, .ints where change: " An empty list removes them; omit to keep them."
        default: ""
        }
        let schema: DynamicGenerationSchema = switch kind {
        case .string: DynamicGenerationSchema(type: String.self)
        case .int: DynamicGenerationSchema(type: Int.self)
        case .bool: DynamicGenerationSchema(type: Bool.self)
        case .strings: DynamicGenerationSchema(arrayOf: DynamicGenerationSchema(type: String.self))
        case .ints: DynamicGenerationSchema(arrayOf: DynamicGenerationSchema(type: Int.self))
        case .choice(let values): DynamicGenerationSchema(name: name, anyOf: values)
        }
        return .init(name: name, description: description + removal, schema: schema, isOptional: true)
    }
}

/// An option's error: the change isn't saved, and the message goes back to the model as the tool's error.
public struct OptionError: Error, Sendable, CustomStringConvertible {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var description: String { message }
}

/// A clash between options' argument names, found when a plug-in is made with them.
public struct OptionProblem: Sendable, Equatable, CustomStringConvertible {
    public let argument: String
    public let option: String
    /// The group or option that already has the argument ("Calendar's details", "acme.videoLink").
    public let clashesWith: String
    public var description: String { "\"\(argument)\" in \(option) is already in \(clashesWith)" }
}

// MARK: - Calendar

/// One of Calendar's own option groups, to remove (`CalendarOptions.removing`) or to cover (`CalendarOption.covers`).
public enum CalendarGroup: String, CaseIterable, Sendable {
    case place, allDay, calendar, alerts, details, timeZone
    case repeats = "repeat"
}

/// A developer's option on Calendar's add and change tools: its arguments reach the model only once a
/// message matches its triggers, and `apply` sets them on the event before it's saved.
public struct CalendarOption: Sendable {
    public enum Tool: Sendable, Hashable {
        case add, update
        var name: String { self == .add ? "addCalendarEvent" : "updateCalendarEvent" }
    }
    public let id: String
    public let tools: Set<Tool>
    public let arguments: [OptionArgument]
    public let triggers: [String]
    /// Ours it stands in for: the tools' descriptions don't say they can't set what it sets.
    public let covers: Set<CalendarGroup>
    /// Raises the rating of a call it's in (never lowers it).
    public let impact: ToolImpact?
    /// Sets its arguments on the event, after ours and before the save. Throw `OptionError` to refuse the change.
    public let apply: (@Sendable (ToolArgumentValues, EKEvent) throws -> Void)?
    /// Its part of a listed event's line ("video call https://…"), so the model can check its work.
    public let describe: (@Sendable (EKEvent) -> String?)?

    public init(id: String, tools: Set<Tool>, arguments: [OptionArgument], triggers: [String], covers: Set<CalendarGroup> = [],
                impact: ToolImpact? = nil, apply: (@Sendable (ToolArgumentValues, EKEvent) throws -> Void)? = nil,
                describe: (@Sendable (EKEvent) -> String?)? = nil) {
        self.id = id
        self.tools = tools
        self.arguments = arguments
        self.triggers = triggers
        self.covers = covers
        self.impact = impact
        self.apply = apply
        self.describe = describe
    }

    var group: ToolOptionGroup { ToolOptionGroup(id: id, tools: tools.map(\.name).sorted(), triggers: triggers) }
}

/// Which option groups Calendar's tools have: ours, less the ones removed, plus a developer's.
public struct CalendarOptions: Sendable {
    public internal(set) var removed: Set<CalendarGroup> = []
    public internal(set) var added: [CalendarOption] = []

    /// Every one of ours, and none added.
    public static var standard: CalendarOptions { CalendarOptions() }

    public func removing(_ groups: CalendarGroup...) -> CalendarOptions {
        var copy = self
        copy.removed.formUnion(groups)
        return copy
    }

    public func adding(_ options: CalendarOption...) -> CalendarOptions {
        var copy = self
        copy.added += options
        return copy
    }

    func problems() -> [OptionProblem] {
        let ours = CalendarEventTools(groups: Set(CalendarGroup.allCases.map(\.rawValue)), options: CalendarOptions(removed: removed),
                                      writableCalendars: [], allCalendars: []).tools()
        return OptionChecks.problems(plugin: "Calendar", ours: ours, ourIDs: CalendarGroup.allCases.map(\.rawValue),
                                     added: added.map { ($0.id, $0.tools.map(\.name), $0.arguments.map(\.name)) })
    }

    func checked(plugin: String) -> CalendarOptions {
        let bad = OptionChecks.report(problems(), plugin: plugin)
        var copy = self
        copy.added.removeAll { bad.contains($0.id) }
        return copy
    }
}

enum OptionChecks {
    static let logger = Logger(subsystem: "ai.thisbrain.locallmlab.tools", category: "Options")

    /// Clashing argument names: an option's against ours (what's left after removing) on the same tool,
    /// and against the options before it; and an id that's already a group's.
    static func problems(plugin: String, ours: [any Tool], ourIDs: [String],
                         added: [(id: String, tools: [String], arguments: [String])]) -> [OptionProblem] {
        var taken: [String: [String: String]] = [:]   // tool → argument → who has it
        for (tool, names) in argumentNames(ours) { for name in names { taken[tool, default: [:]][name] = "\(plugin)'s \(tool)" } }
        var problems: [OptionProblem] = []
        var ids = Set(ourIDs)
        for option in added {
            if !ids.insert(option.id).inserted {
                problems.append(OptionProblem(argument: "(id)", option: option.id, clashesWith: "another group with id \"\(option.id)\""))
            }
            for tool in option.tools {
                for argument in option.arguments {
                    if let owner = taken[tool]?[argument] {
                        problems.append(OptionProblem(argument: argument, option: option.id, clashesWith: owner))
                    } else {
                        taken[tool, default: [:]][argument] = option.id
                    }
                }
            }
        }
        return problems
    }

    /// Reports each problem, an assertion in a debug build so it's seen while the app is made, and a log line in a
    /// release build; returns the ids of the options to leave out.
    static func report(_ problems: [OptionProblem], plugin: String) -> Set<String> {
        for problem in problems {
            logger.error("\(plugin, privacy: .public): \(problem.description, privacy: .public); the option is left out")
            assertionFailure("\(plugin): \(problem). Rename the argument, or remove the group it clashes with.")
        }
        return Set(problems.map(\.option))
    }
}

/// Each tool's argument names, from its schema's JSON.
func argumentNames(_ tools: [any Tool]) -> [String: Set<String>] {
    Dictionary(tools.map { tool in
        let data = try? JSONEncoder().encode(tool.parameters)
        let object = data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        return (tool.name, Set(((object?["properties"] as? [String: Any]) ?? [:]).keys))
    }, uniquingKeysWith: { first, _ in first })
}

// MARK: - Reminders

/// One of Reminders' own option groups, to remove (`ReminderOptions.removing`) or to cover (`ReminderOption.covers`).
public enum ReminderGroup: String, CaseIterable, Sendable {
    case list, priority, alerts, details
    case repeats = "repeat"
}

/// A developer's option on Reminders' add and change tools, as `CalendarOption` is for events.
public struct ReminderOption: Sendable {
    public enum Tool: Sendable, Hashable {
        case add, update
        var name: String { self == .add ? "addReminder" : "updateReminder" }
    }
    public let id: String
    public let tools: Set<Tool>
    public let arguments: [OptionArgument]
    public let triggers: [String]
    public let covers: Set<ReminderGroup>
    public let impact: ToolImpact?
    public let apply: (@Sendable (ToolArgumentValues, EKReminder) throws -> Void)?
    public let describe: (@Sendable (EKReminder) -> String?)?

    public init(id: String, tools: Set<Tool>, arguments: [OptionArgument], triggers: [String], covers: Set<ReminderGroup> = [],
                impact: ToolImpact? = nil, apply: (@Sendable (ToolArgumentValues, EKReminder) throws -> Void)? = nil,
                describe: (@Sendable (EKReminder) -> String?)? = nil) {
        self.id = id
        self.tools = tools
        self.arguments = arguments
        self.triggers = triggers
        self.covers = covers
        self.impact = impact
        self.apply = apply
        self.describe = describe
    }

    var group: ToolOptionGroup { ToolOptionGroup(id: id, tools: tools.map(\.name).sorted(), triggers: triggers) }
}

/// Which option groups Reminders' tools have: ours, less the ones removed, plus a developer's.
public struct ReminderOptions: Sendable {
    public internal(set) var removed: Set<ReminderGroup> = []
    public internal(set) var added: [ReminderOption] = []

    public static var standard: ReminderOptions { ReminderOptions() }

    public func removing(_ groups: ReminderGroup...) -> ReminderOptions {
        var copy = self
        copy.removed.formUnion(groups)
        return copy
    }

    public func adding(_ options: ReminderOption...) -> ReminderOptions {
        var copy = self
        copy.added += options
        return copy
    }

    func problems() -> [OptionProblem] {
        let ours = ReminderTools(groups: Set(ReminderGroup.allCases.map(\.rawValue)), options: ReminderOptions(removed: removed),
                                 writableLists: [], allLists: []).tools()
        return OptionChecks.problems(plugin: "Reminders", ours: ours, ourIDs: ReminderGroup.allCases.map(\.rawValue),
                                     added: added.map { ($0.id, $0.tools.map(\.name), $0.arguments.map(\.name)) })
    }

    func checked(plugin: String) -> ReminderOptions {
        let bad = OptionChecks.report(problems(), plugin: plugin)
        var copy = self
        copy.added.removeAll { bad.contains($0.id) }
        return copy
    }
}

// MARK: - Contacts

/// One of Contacts' own option groups, to remove (`ContactOptions.removing`) or to cover (`ContactOption.covers`).
public enum ContactGroup: String, CaseIterable, Sendable {
    case labels, work, personal, links
}

/// A developer's option on Contacts' add and change tools. `keys` names every contact field it reads or
/// writes (`CNContactNoteKey` and the like): they're added to each fetch, since the Contacts framework raises an
/// exception for a field that wasn't fetched.
public struct ContactOption: Sendable {
    public enum Tool: Sendable, Hashable {
        case add, update
        var name: String { self == .add ? "addContact" : "updateContact" }
    }
    public let id: String
    public let tools: Set<Tool>
    public let arguments: [OptionArgument]
    public let triggers: [String]
    public let keys: [String]
    public let covers: Set<ContactGroup>
    public let impact: ToolImpact?
    public let apply: (@Sendable (ToolArgumentValues, CNMutableContact) throws -> Void)?
    public let describe: (@Sendable (CNContact) -> String?)?

    public init(id: String, tools: Set<Tool>, arguments: [OptionArgument], triggers: [String], keys: [String] = [],
                covers: Set<ContactGroup> = [], impact: ToolImpact? = nil,
                apply: (@Sendable (ToolArgumentValues, CNMutableContact) throws -> Void)? = nil,
                describe: (@Sendable (CNContact) -> String?)? = nil) {
        self.id = id
        self.tools = tools
        self.arguments = arguments
        self.triggers = triggers
        self.keys = keys
        self.covers = covers
        self.impact = impact
        self.apply = apply
        self.describe = describe
    }

    var group: ToolOptionGroup { ToolOptionGroup(id: id, tools: tools.map(\.name).sorted(), triggers: triggers) }
}

/// Which option groups Contacts' tools have: ours, less the ones removed, plus a developer's.
public struct ContactOptions: Sendable {
    public internal(set) var removed: Set<ContactGroup> = []
    public internal(set) var added: [ContactOption] = []

    public static var standard: ContactOptions { ContactOptions() }

    public func removing(_ groups: ContactGroup...) -> ContactOptions {
        var copy = self
        copy.removed.formUnion(groups)
        return copy
    }

    public func adding(_ options: ContactOption...) -> ContactOptions {
        var copy = self
        copy.added += options
        return copy
    }

    func problems() -> [OptionProblem] {
        let ours = ContactTools(groups: Set(ContactGroup.allCases.map(\.rawValue)), options: ContactOptions(removed: removed)).tools()
        return OptionChecks.problems(plugin: "Contacts", ours: ours, ourIDs: ContactGroup.allCases.map(\.rawValue),
                                     added: added.map { ($0.id, $0.tools.map(\.name), $0.arguments.map(\.name)) })
    }

    func checked(plugin: String) -> ContactOptions {
        let bad = OptionChecks.report(problems(), plugin: plugin)
        var copy = self
        copy.added.removeAll { bad.contains($0.id) }
        return copy
    }
}

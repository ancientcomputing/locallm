import Contacts
import Foundation
import LocalLMLabSDKCore
import FoundationModels

// The Contacts plug-in's tools with option groups. Search, list and delete are the 3.0 tools as they were;
// add and change build their schema at runtime, as Calendar's and Reminders' do. The change keeps 3.0's confirmation:
// its rating names the cards it changes (`UpdateContactTool.impact`) and pins them, under the same key, so the call
// changes exactly the cards the user approved.

/// Contacts' option groups, and the tools each adds arguments to.
enum ContactGroups {
    static let labels = "labels", work = "work", personal = "personal", links = "links"

    static let add = "addContact", update = "updateContact"

    static func all() -> [ToolOptionGroup] {
        [
            ToolOptionGroup(id: labels, tools: [add, update], triggers: [
                #"(?i)\b(work|mobile|home|cell|main|office|personal|school) (number|email|phone|address|line)\b"#,
                #"(?i)\bas (mobile|work|home|main|cell)\b"#, #"(?i)\b(mobile|cell|iphone|label\w*)\b"#]),
            ToolOptionGroup(id: work, tools: [add, update], triggers: [
                #"(?i)\b(job title|title|position|role|department|team)\b"#,
                #"(?i)\b(director|manager|engineer|designer|lead|head|president|officer|analyst|consultant|vp|ceo|cto)\b"#]),
            ToolOptionGroup(id: personal, tools: [add, update], triggers: [
                #"(?i)\b(birthday|born|nickname|middle name|goes by)\b"#, #"['‘"“][A-Z][a-z]+['’"”]"#,
                // Three or more names after "Add": a middle name, or two family names ("Elena María García López").
                #"\bAdd [A-Z]\p{L}+ [A-Z]\p{L}+ [A-Z]\p{L}+"#]),
            ToolOptionGroup(id: links, tools: [add, update], triggers: [
                #"https?://"#, #"(?i)\b(website|site|linkedin|homepage|url|link)\b"#, #"\b[\w-]+\.(com|org|net|io|dev|me|example)\b"#]),
        ]
    }

    /// What no group adds, said on add and change.
    static let unsupported = "Notes and groups aren't available: say so plainly."
}

/// The five Contacts tools for one set of option groups.
struct ContactTools: GroupedToolSet {
    let groups: Set<String>
    /// Ours removed, and a developer's added.
    var options: ContactOptions = .standard

    private func has(_ group: String) -> Bool {
        groups.contains(group) && !options.removed.contains { $0.rawValue == group }
    }

    /// Whether add and change can set what `group` sets: ours is in, or a developer's option in the conversation covers it.
    func can(_ group: String) -> Bool {
        has(group) || options.added.contains { groups.contains($0.id) && $0.covers.contains { $0.rawValue == group } }
    }

    func extras(_ tool: ContactOption.Tool) -> [ContactOption] {
        options.added.filter { groups.contains($0.id) && $0.tools.contains(tool) }
    }

    func impact(_ base: ToolImpact, _ tool: ContactOption.Tool) -> ToolImpact {
        extras(tool).compactMap(\.impact).reduce(base) { max($0, $1) }
    }

    func tools() -> [any Tool] {
        [SearchContactsTool(), ListContactsTool(), add(), ContactUpdateTool(groups: groups, options: options), ContactDeleteTool()]
    }

    // MARK: addContact

    func add() -> GroupedTool {
        var properties: [DynamicGenerationSchema.Property] = [
            string("givenName", "The contact's given (first) name only. For a full name such as \"Ana Lopez\", this is \"Ana\".", optional: false),
            string("familyName", "The contact's family (last) name: \"Lopez\" for \"Ana Lopez\". Omit only when the user gave one name."),
            string("organization", "The contact's organization/company. Omit if not applicable."),
            strings("phoneNumbers", "Phone numbers to add, if any." + labelHint("\"mobile: 415-555-0199\"")),
            strings("emails", "Email addresses to add, if any." + labelHint("\"work: jamie@acme.example\"")),
            strings("addresses", "Postal addresses, each on one line, e.g. \"12 Elm Street, Springfield, IL 62701\". Omit if none."
                + labelHint("\"work: 1 Infinite Loop, Cupertino, CA\"")),
        ]
        properties += detailProperties(update: false)
        properties += extras(.add).flatMap { $0.arguments.map { $0.property(change: false) } }
        var description = "Creates a new Contact with a name, and optionally an organization, phone numbers, email addresses "
            + "and postal addresses. To change someone already in Contacts, use updateContact instead."
        if !has(ContactGroups.labels) { description += " Every phone number is saved as \"main\" and every email and address as \"home\"." }
        if let sentence = CalendarEventTools.cantSentence("set", cantSet(), nil) {
            description += " " + sentence + ": say plainly what wasn't set."
        }
        description += " " + ContactGroups.unsupported
        let groups = groups, extras = extras(.add)
        return make(ContactGroups.add, description, properties, impact: impact(.mutate, .add)) { args in
            ContactEdits.add(args, groups: groups, extras: extras)
        }
    }

    /// What add and change can't set while their groups are away.
    func cantSet() -> [String] {
        var cant: [String] = []
        if !can(ContactGroups.personal) { cant.append("a birthday, nickname or middle name") }
        if !can(ContactGroups.work) { cant.append("a job title or department") }
        if !can(ContactGroups.links) { cant.append("links") }
        return cant
    }

    fileprivate func labelHint(_ example: String) -> String {
        has(ContactGroups.labels) ? " Each may start with its label and a colon, e.g. \(example): mobile, home, work, main, iPhone, school or other." : ""
    }

    fileprivate func strings(_ name: String, _ description: String) -> DynamicGenerationSchema.Property {
        .init(name: name, description: description, schema: DynamicGenerationSchema(arrayOf: DynamicGenerationSchema(type: String.self)),
              isOptional: true)
    }

    fileprivate func detailProperties(update: Bool) -> [DynamicGenerationSchema.Property] {
        var properties: [DynamicGenerationSchema.Property] = []
        let removes = update ? " An empty string removes it; omit to keep it." : ""
        if has(ContactGroups.work) {
            properties.append(string("jobTitle", "Their job title, e.g. \"Product Manager\"." + removes))
            properties.append(string("department", "Their department, e.g. \"Design\"." + removes))
        }
        if has(ContactGroups.personal) {
            properties.append(string("middleName", "Their middle name." + removes))
            properties.append(string("nickname", "What they go by, e.g. \"Bobby\"." + removes))
            properties.append(string("birthday", "Their birthday with its year when the user gives one, e.g. \"1990-06-04\" for June 4 1990; \"03-03\" for March 3 with no year." + removes))
        }
        if has(ContactGroups.links) {
            properties.append(strings(update ? "addUrls" : "urls", (update ? "Links to add alongside the ones they have" : "Links")
                + ", e.g. \"https://avery.example.com\"."))
        }
        return properties
    }
}

/// updateContact with option groups: a runtime schema, and 3.0's confirmation (rating and pin) kept.
struct ContactUpdateTool: Tool, CallImpactRatedTool, ToolStatusTextProviding, TargetResolvingTool {
    typealias Arguments = GeneratedContent
    let name = ContactGroups.update
    let description: String
    let parameters: GenerationSchema
    let groups: Set<String>
    let options: ContactOptions
    let impact: ToolImpact

    init(groups: Set<String>, options: ContactOptions = .standard) {
        self.groups = groups
        self.options = options
        let set = ContactTools(groups: groups, options: options)
        impact = set.impact(.mutate, .update)
        let has = { (group: String) in groups.contains(group) && !options.removed.contains { $0.rawValue == group } }
        var properties: [DynamicGenerationSchema.Property] = [
            set.string("currentGivenName", "The contact's CURRENT given name, as shown after \"given:\" (\"Ziggy\" for \"Ziggy Lee [given: Ziggy, family: Lee]\"), not the full name. It only finds the contact: a new name goes in newGivenName.", optional: false),
            set.string("currentFamilyName", "Their current family name, as shown after \"family:\". Only needed when the given name isn't unique."),
            set.string("newGivenName", "The NEW given (first) name — required whenever the user is asking to rename this contact's first name. Omit to leave the given name unchanged."),
            set.string("newFamilyName", "The NEW family (last) name. Omit to leave the family name unchanged."),
            set.string("newOrganization", "New organization/company. Omit to leave it unchanged."),
            set.strings("newPhoneNumbers", "Replaces every phone number this contact has. Omit to leave phone numbers unchanged." + set.labelHint("\"mobile: 415-555-0199\"")),
            set.strings("newEmails", "Replaces every email address this contact has. Omit to leave email addresses unchanged." + set.labelHint("\"work: jamie@acme.example\"")),
            set.strings("newAddresses", "Replaces every postal address this contact has (e.g. they moved), each on one line. Omit to leave addresses unchanged."),
            set.strings("addPhoneNumbers", "Phone numbers to add alongside the ones the contact already has. Omit if none."
                + (has(ContactGroups.labels) ? " One they already have, given with a label, takes that label (\"mobile: 415-555-0166\")." : "")),
            set.strings("addEmails", "Email addresses to add alongside the ones the contact already has. Omit if none."),
            set.strings("addAddresses", "Postal addresses to add alongside the ones the contact already has, each on one line. Omit if none."),
            set.int("card", "Which contact, when several share this name: N from \"card N of M\" in searchContacts/listContacts' output. Omit when the name is unique."),
            set.bool("allCards", "true to make the same change to every contact with this name, e.g. when the user says both or all of them. Omit otherwise."),
        ]
        properties += set.detailProperties(update: true)
        properties += set.extras(.update).flatMap { $0.arguments.map { $0.property(change: true) } }
        // The first sentence names what the groups add, as Calendar's does: Apple's tool step reads only it.
        var changes = ["name", "organization", "phone numbers/emails"]
        if has(ContactGroups.labels) { changes.append("labels") }
        if has(ContactGroups.work) { changes.append("job title") }
        if has(ContactGroups.personal) { changes.append("birthday, nickname") }
        if has(ContactGroups.links) { changes.append("links") }
        // With no groups, 3.0's first sentence exactly: Apple's picker reads it (ApplePickerInputTests).
        let what = changes.count == 3 ? "name, organization, and/or phone numbers/emails"
            : changes.dropLast().joined(separator: ", ") + " and/or " + changes.last!
        var description = "Modifies an existing Contact — \(what). "
            + "Call searchContacts or listContacts first, even when the user gave the full name, and copy the given and family names it shows. "
            + "Give only what the user asked to change, each in its own field. add… lists go alongside what the contact has; new… lists replace it all. "
            + "When several contacts share the name (\"card 1 of 2\"), pass card for one, or allCards for every one."
        if !has(ContactGroups.labels) { description += " New phone numbers are saved as \"main\" and emails and addresses as \"home\"." }
        if let sentence = CalendarEventTools.cantSentence("set", set.cantSet(), nil) {
            description += " " + sentence + ": say so plainly if the user asks."
        }
        description += " " + ContactGroups.unsupported
        self.description = description
        self.parameters = (try? GenerationSchema(root: DynamicGenerationSchema(name: name, properties: properties), dependencies: []))
            ?? (try! GenerationSchema(root: DynamicGenerationSchema(name: name, properties: []), dependencies: []))
    }

    func call(arguments: GeneratedContent) async throws -> String {
        let args = ToolArgumentValues(values: MCPTool.convertToMCPArguments(arguments))
        let change = ContactEdits.Change(args, groups: groups)
        if let error = change.error { return error }
        // The cards the user approved: the SDK checked they're still the ones this call names.
        let pinned = ToolCallContext.current?.approvedTargets?.map(\.id)
        let result = ContactsAccess.updateContact(
            givenName: change.base.currentGivenName, familyName: change.base.currentFamilyName, newGivenName: change.base.newGivenName,
            newFamilyName: change.base.newFamilyName, newOrganization: change.base.newOrganization,
            newPhoneNumbers: change.labeled.newPhoneNumbers, newEmails: change.labeled.newEmails, newAddresses: change.labeled.newAddresses,
            addPhoneNumbers: change.labeled.addPhoneNumbers ?? [], addEmails: change.labeled.addEmails ?? [],
            addAddresses: change.labeled.addAddresses ?? [], card: change.base.card, allCards: change.base.allCards ?? false,
            pinned: pinned, labels: groups.contains(ContactGroups.labels), details: change.details,
            extras: ContactEdits.applying(ContactTools(groups: groups, options: options).extras(.update), args))
        if let error = result.error { return "Error: \(error)" }
        guard result.success else { return "Error: could not update the contact." }
        if result.changed > 1 { return "Updated all \(result.changed) contacts named \"\(change.base.currentGivenName)\"." }
        return "Updated contact \"\(change.base.currentGivenName)\"" + (change.base.card.map { " (card \($0))" } ?? "") + "."
    }

    func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }

    /// As 3.0's: the cards it names, and destructive only when a `new…` list takes something off a card.
    func callImpact(for arguments: GeneratedContent) -> CallImpact? {
        guard let (change, cards) = cards(arguments) else { return nil }
        return UpdateContactTool.impact(of: change.base, on: cards)
    }

    /// The cards it names, for the SDK's approval check: the change touches exactly the ones the user approved.
    func targets(for arguments: GeneratedContent) async -> [ToolTarget]? {
        cards(arguments)?.1.map { ToolTarget(id: $0.identifier, label: ContactsAccess.label($0)) }
    }

    private func cards(_ arguments: GeneratedContent) -> (ContactEdits.Change, [ContactsAccess.ContactSummary])? {
        let change = ContactEdits.Change(ToolArgumentValues(values: MCPTool.convertToMCPArguments(arguments)), groups: groups)
        guard change.error == nil,
              let cards = ContactsAccess.resolvedForConfirmation(
                givenName: change.base.currentGivenName, familyName: change.base.currentFamilyName, card: change.base.card,
                allCards: change.base.allCards ?? false, allCardsAllowed: true) else { return nil }
        return (change, cards)
    }
}

/// deleteContact as 3.0 has it (same arguments and wording), with the SDK's approval check in place of its own pin.
struct ContactDeleteTool: Tool, CallImpactRatedTool, ToolStatusTextProviding, TargetResolvingTool {
    typealias Arguments = DeleteContactTool.Arguments
    let name = "deleteContact"
    let description = DeleteContactTool.defaultDescription
    var impact: ToolImpact { .destructive }

    func call(arguments: Arguments) async throws -> String {
        let result = ContactsAccess.deleteContact(givenName: arguments.currentGivenName, familyName: arguments.currentFamilyName,
                                                  card: arguments.card, pinned: ToolCallContext.current?.approvedTargets?.map(\.id))
        if let error = result.error { return "Error: \(error)" }
        guard result.success else { return "Error: could not delete the contact." }
        return "Deleted contact \"\(arguments.currentGivenName)\"."
    }

    func callImpact(for arguments: GeneratedContent) -> CallImpact? {
        card(arguments).map(DeleteContactTool.impact(on:))
    }

    func targets(for arguments: GeneratedContent) async -> [ToolTarget]? {
        card(arguments).map { [ToolTarget(id: $0.identifier, label: ContactsAccess.label($0))] }
    }

    func statusText(for arguments: GeneratedContent?) -> ToolStatusText? { ToolStatusTexts.builtIn[name] }

    private func card(_ arguments: GeneratedContent) -> ContactsAccess.ContactSummary? {
        guard let arguments = try? Arguments(arguments) else { return nil }
        return ContactsAccess.resolvedForConfirmation(givenName: arguments.currentGivenName, familyName: arguments.currentFamilyName,
                                                      card: arguments.card, allCards: false, allCardsAllowed: false)?.first
    }
}

// MARK: - Contacts

/// What the Contacts tools' groups do. Every argument is checked before anything is saved.
enum ContactEdits {
    /// A change's arguments: `base` as 3.0's tool takes them with labels taken off (what the confirmation compares with
    /// the cards), `labeled` as the model sent them, and the groups' details.
    struct Change {
        var base: UpdateContactTool.Arguments
        var labeled: UpdateContactTool.Arguments
        var details = ContactsAccess.ContactDetails()
        var error: String?

        init(_ args: ToolArgumentValues, groups: Set<String>) {
            labeled = UpdateContactTool.Arguments(
                currentGivenName: args.string("currentGivenName") ?? "", currentFamilyName: args.string("currentFamilyName"),
                newGivenName: args.string("newGivenName"), newFamilyName: args.string("newFamilyName"),
                newOrganization: args.string("newOrganization"), newPhoneNumbers: args.list("newPhoneNumbers"),
                newEmails: args.list("newEmails"), newAddresses: args.list("newAddresses"), addPhoneNumbers: args.list("addPhoneNumbers"),
                addEmails: args.list("addEmails"), addAddresses: args.list("addAddresses"), card: args.int("card"),
                allCards: args.bool("allCards"))
            base = labeled
            if groups.contains(ContactGroups.labels) {
                base.newPhoneNumbers = ContactsAccess.unlabeled(labeled.newPhoneNumbers)
                base.newEmails = ContactsAccess.unlabeled(labeled.newEmails)
                base.newAddresses = ContactsAccess.unlabeled(labeled.newAddresses)
                base.addPhoneNumbers = ContactsAccess.unlabeled(labeled.addPhoneNumbers)
                base.addEmails = ContactsAccess.unlabeled(labeled.addEmails)
                base.addAddresses = ContactsAccess.unlabeled(labeled.addAddresses)
            }
            if labeled.currentGivenName.isEmpty { error = "Error: currentGivenName is required." }
            switch ContactEdits.details(args, groups: groups, update: true) {
            case .success(let made): details = made
            case .failure(let failure): error = failure.message
            }
        }

    }

    /// The Work, Personal and Links groups' values a call sent, each checked; only the groups the tool has are read.
    static func details(_ args: ToolArgumentValues, groups: Set<String>, update: Bool) -> Result<ContactsAccess.ContactDetails, CalendarEdits.Failure> {
        var details = ContactsAccess.ContactDetails()
        let text = { (name: String) in update ? args.raw(name) : args.string(name) }
        if groups.contains(ContactGroups.work) {
            details.jobTitle = text("jobTitle")
            details.department = text("department")
        }
        if groups.contains(ContactGroups.personal) {
            details.middleName = text("middleName")
            details.nickname = text("nickname")
            if let birthday = text("birthday") {
                if birthday.isEmpty {
                    details.removeBirthday = true
                } else {
                    guard let day = Self.birthday(birthday) else {
                        return .failure(CalendarEdits.Failure(message: "Error: could not parse birthday. Use \"yyyy-MM-dd\", or \"MM-dd\" without a year."))
                    }
                    details.birthday = day
                }
            }
        }
        if groups.contains(ContactGroups.links), let urls = args.list(update ? "addUrls" : "urls") {
            guard urls.count <= 10 else { return .failure(CalendarEdits.Failure(message: "Error: at most 10 links at a time.")) }
            // "avery.example.com" is a link too: given a scheme when it has none.
            details.urls = urls.map { $0.contains("://") ? $0 : "https://" + $0 }
            guard details.urls.allSatisfy({ URL(string: $0)?.host?.contains(".") == true }) else {
                return .failure(CalendarEdits.Failure(message: "Error: each link must be a web address, such as \"https://avery.example.com\"."))
            }
        }
        return .success(details)
    }

    /// "1990-06-04" or "06-04" (or "--06-04"): a real day, with the year when given.
    static func birthday(_ text: String) -> DateComponents? {
        let parts = text.trimmingCharacters(in: CharacterSet(charactersIn: " -")).split(separator: "-").map { Int($0) }
        guard parts.allSatisfy({ $0 != nil }) else { return nil }
        let numbers = parts.map { $0! }
        let (year, month, day): (Int?, Int, Int)
        switch numbers.count {
        case 3: (year, month, day) = (numbers[0], numbers[1], numbers[2])
        case 2: (year, month, day) = (nil, numbers[0], numbers[1])
        default: return nil
        }
        guard (1...12).contains(month), (1...31).contains(day), year.map({ (1800...2200).contains($0) }) ?? true else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        // The day must exist: February 30 is refused; February 29 without a year is fine.
        guard calendar.date(from: DateComponents(year: year ?? 2000, month: month, day: day)).map({
            calendar.component(.day, from: $0) == day }) == true else { return nil }
        return DateComponents(year: year, month: month, day: day)
    }

    // MARK: add

    /// A developer's options' `apply`, in order, before the save: an error stops it.
    static func applying(_ extras: [ContactOption], _ args: ToolArgumentValues) -> ((CNMutableContact) -> String?)? {
        guard !extras.isEmpty else { return nil }
        return { contact in
            for option in extras {
                do { try option.apply?(args, contact) } catch let error as OptionError {
                    return error.message
                } catch {
                    return "\(option.id): \(error.localizedDescription)"
                }
            }
            return nil
        }
    }

    static func add(_ args: ToolArgumentValues, groups: Set<String>, extras: [ContactOption] = []) -> String {
        guard let givenName = args.string("givenName") else { return "Error: a given name is required." }
        let details: ContactsAccess.ContactDetails
        switch self.details(args, groups: groups, update: false) {
        case .success(let made): details = made
        case .failure(let error): return error.message
        }
        let familyName = args.string("familyName")
        let existing = ContactsAccess.countContacts(givenName: givenName, familyName: familyName)
        let result = ContactsAccess.addContact(givenName: givenName, familyName: familyName ?? "", organization: args.string("organization"),
                                               phoneNumbers: args.list("phoneNumbers") ?? [], emails: args.list("emails") ?? [],
                                               addresses: args.list("addresses") ?? [], labels: groups.contains(ContactGroups.labels),
                                               details: details, extras: applying(extras, args))
        if let error = result.error { return "Error: \(error)" }
        guard result.success else { return "Error: could not create the contact." }
        guard existing > 0 else { return "Created contact \"\(givenName)\"." }
        let card = result.identifier.flatMap { ContactsAccess.cardNumber(of: $0, givenName: givenName, familyName: familyName) }
        return "Created contact \"\(givenName)\"." + AddContactTool.duplicateNote(card: card)
    }
}

extension ToolArgumentValues {
    /// A list of non-empty strings; nil when the argument wasn't sent. A lone string counts as a list of one.
    func list(_ name: String) -> [String]? {
        guard values[name] != nil else { return nil }
        return strings(name)?.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
}

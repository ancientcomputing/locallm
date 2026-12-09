import Foundation
import LocalLMLabSDKCore
import FoundationModels

// Ready-to-use FoundationModels Tools wrapping ContactsAccess. See
// CalendarTools.swift's file-level comment for the "Path A vs Path B"
// framing — everything there applies here too.

// givenName/familyName are shown as their own explicitly labeled fields,
// not just folded into the composed display name — a real, observed gap
// without this: updateContact/deleteContact ask for givenName/familyName
// separately, but a caller only ever seeing "Ziggy TestDoNotKeep" (the
// composed name) has no reliable way to know where to split it, especially
// for names that don't follow "first last." Showing the actual components
// lets a caller copy them verbatim instead of guessing.
func formatContact(_ contact: ContactsAccess.ContactSummary) -> String {
    var line = contact.name
    if let card = contact.card, let cards = contact.cardsWithName {
        line += " (card \(card) of \(cards))"
    }
    line += " [given: \(contact.givenName)"
    if let familyName = contact.familyName, !familyName.isEmpty {
        line += ", family: \(familyName)"
    }
    line += "]"
    if let organization = contact.organization, !organization.isEmpty {
        line += " (\(organization))"
    }
    // Each number and email with its label ("415-555-0199 (mobile)"), so a model can check a label it set.
    func labeled(_ values: [String], _ labels: [String]?) -> String {
        values.enumerated().map { index, value in
            let label = labels.flatMap { index < $0.count ? $0[index] : nil } ?? ""
            return label.isEmpty ? value : "\(value) (\(label))"
        }.joined(separator: ", ")
    }
    if !contact.phoneNumbers.isEmpty {
        line += " — \(labeled(contact.phoneNumbers, contact.phoneLabels))"
    }
    if !contact.emails.isEmpty {
        line += " — \(labeled(contact.emails, contact.emailLabels))"
    }
    if let addresses = contact.addresses, !addresses.isEmpty {
        line += " — " + addresses.joined(separator: "; ")
    }
    let more = [contact.jobTitle.map { "job title \($0)" }, contact.department.map { "department \($0)" },
                contact.nickname.map { "nickname \($0)" }, contact.birthday.map { "birthday \($0)" },
                contact.urls.map { "links " + $0.joined(separator: ", ") }].compactMap { $0 } + contact.extras
    if !more.isEmpty { line += " [" + more.joined(separator: "; ") + "]" }
    return line
}

@available(macOS 26.0, *)
struct SearchContactsTool: Tool {
    // The "Only call this when..." sentence was added after observing the
    // on-device model call this speculatively on an unrelated prompt just
    // because it contained a capitalized word — not a guaranteed fix (small
    // models don't always follow scope hints), but a real mitigation.
    public static let defaultDescription = "Searches the user's Contacts by name, phone number or email address and returns matching contacts — name, organization, phone numbers, and email addresses. Only call this when the user is explicitly asking to look up, find, or search for a person in their Contacts — not for spelling, definitions, or other questions that merely contain a capitalized word. Read-only; cannot create, modify, or delete contacts. Requires Contacts access to have been granted first."

    public let name = "searchContacts"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "A name (or part of one), e.g. 'Alex' or 'Alex Kim'; or a whole phone number or email address, to find whose it is.")
        public var query: String
        @Guide(description: "Maximum number of matches to return. Defaults to 10 if omitted; capped at 50.")
        public var limit: Int?

        public init(query: String, limit: Int? = nil) {
            self.query = query
            self.limit = limit
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        let trimmedQuery = arguments.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else {
            return "Error: query must not be empty."
        }
        let limit = min(max(arguments.limit ?? 10, 1), 50)
        let contacts = ContactsAccess.search(query: trimmedQuery, limit: limit)
        guard !contacts.isEmpty else {
            return "No contacts found matching \"\(trimmedQuery)\"."
        }
        return contacts.map(formatContact).joined(separator: "\n")
    }
}

@available(macOS 26.0, *)
struct ListContactsTool: Tool {
    public static let defaultDescription = "Lists contacts from the user's Contacts, alphabetically by first name (default 50, max 200) — name, organization, phone numbers, and email addresses. Read-only; cannot create, modify, or delete contacts. Requires Contacts access to have been granted first."

    public let name = "listContacts"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "Maximum number of contacts to return. Defaults to 50 if omitted; capped at 200.")
        public var limit: Int?

        public init(limit: Int? = nil) {
            self.limit = limit
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        let limit = min(max(arguments.limit ?? 50, 1), 200)
        let contacts = ContactsAccess.list(limit: limit)
        guard !contacts.isEmpty else {
            return "No contacts found."
        }
        return contacts.map(formatContact).joined(separator: "\n")
    }
}

@available(macOS 26.0, *)
struct AddContactTool: Tool {
    public static let defaultDescription = "Creates a new Contact with a name, and optionally an organization, phone numbers, email addresses and postal addresses. To change someone already in Contacts, use updateContact instead. Every phone number is saved as \"main\" and every email and address as \"home\"; it can't set a birthday, job title or nickname: say plainly what wasn't set."

    public let name = "addContact"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "The contact's given (first) name only. For a full name such as \"Ana Lopez\", this is \"Ana\".")
        public var givenName: String
        @Guide(description: "The contact's family (last) name: \"Lopez\" for \"Ana Lopez\". Omit only when the user gave one name.")
        public var familyName: String?
        @Guide(description: "The contact's organization/company. Omit if not applicable.")
        public var organization: String?
        @Guide(description: "Phone numbers to add, if any.")
        public var phoneNumbers: [String]?
        @Guide(description: "Email addresses to add, if any.")
        public var emails: [String]?
        @Guide(description: "Postal addresses, each on one line, e.g. \"12 Elm Street, Springfield, IL 62701\". Omit if none.")
        public var addresses: [String]?

        public init(givenName: String, familyName: String? = nil, organization: String? = nil, phoneNumbers: [String]? = nil, emails: [String]? = nil,
                    addresses: [String]? = nil) {
            self.givenName = givenName
            self.familyName = familyName
            self.organization = organization
            self.phoneNumbers = phoneNumbers
            self.emails = emails
            self.addresses = addresses
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        let givenName = arguments.givenName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !givenName.isEmpty else {
            return "Error: a given name is required."
        }
        let existing = ContactsAccess.countContacts(givenName: givenName, familyName: arguments.familyName)
        let result = ContactsAccess.addContact(givenName: givenName, familyName: arguments.familyName ?? "", organization: arguments.organization, phoneNumbers: arguments.phoneNumbers ?? [], emails: arguments.emails ?? [],
                                               addresses: arguments.addresses ?? [])
        if let error = result.error {
            return "Error: \(error)"
        }
        guard result.success else {
            return "Error: could not create the contact."
        }
        guard existing > 0 else { return "Created contact \"\(givenName)\"." }
        let card = result.identifier.flatMap {
            ContactsAccess.cardNumber(of: $0, givenName: givenName, familyName: arguments.familyName)
        }
        return "Created contact \"\(givenName)\"." + Self.duplicateNote(card: card)
    }

    /// Added anyway (two people can share a name), but a change asked as a new contact leaves two, so the model is told,
    /// with the new card's number so it deletes the right one.
    static func duplicateNote(card: (card: Int, of: Int)?) -> String {
        let which = card.map { "the new one (card \($0.card) of \($0.of)) with deleteContact and card: \($0.card)" }
            ?? "the new one with deleteContact"
        return " Note: a contact with this name already existed. If the user meant to change that one, delete \(which), "
            + "and change the existing one with updateContact."
    }
}

// Modifies an existing contact, found by given(+family) name — not an
// opaque id, same redesign and reasoning as UpdateCalendarEventTool/
// UpdateReminderTool. currentGivenName/currentFamilyName locate the
// contact; new* fields describe the change — kept as separate field names
// (not overloading "givenName" for both), same lesson learned from
// Calendar's date/newDate collision. newPhoneNumbers/newEmails, when
// provided, wholesale-replace the contact's existing list.
@available(macOS 26.0, *)
struct UpdateContactTool: Tool {
    public static let defaultDescription = "Modifies an existing Contact — name, organization, and/or phone numbers/emails. Call searchContacts or listContacts FIRST, even if the user already said the contact's full name in their request — never split a name from the conversation yourself into currentGivenName/currentFamilyName, since a full name doesn't always split into given/family the way it looks. Use the exact given/family name shown in that tool's output (each contact's \"[given: ..., family: ...]\" fields), not the id and not the full composed name. Each field is independently optional: provide only the ones the user actually asked to change, and never copy a value from one field into another (e.g. never set newFamilyName to the newOrganization value). To add a phone number, email or address alongside the ones the contact has, use addPhoneNumbers, addEmails or addAddresses; newPhoneNumbers, newEmails and newAddresses replace the whole list. When several contacts share the name, searchContacts shows them as \"card 1 of 2\" and so on: pass card for one of them, or allCards to change every one (e.g. when the user says both). New phone numbers are saved as \"main\" and emails and addresses as \"home\"; it can't set a birthday, job title or nickname: say so plainly if the user asks."

    public let name = "updateContact"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "The contact's CURRENT given (first) name — use the value shown after \"given:\" in searchContacts/listContacts' output, NOT the full composed display name shown before it (e.g. for \"Ziggy TestDoNotKeep [given: Ziggy, family: TestDoNotKeep]\", this field is \"Ziggy\", not \"Ziggy TestDoNotKeep\"). Used only to find the right contact — do NOT put a new/destination name here, even if the user is asking to rename them; that goes in newGivenName instead.")
        public var currentGivenName: String
        @Guide(description: "The contact's current family (last) name — use the value shown after \"family:\" in searchContacts/listContacts' output, if any. Only needed to disambiguate contacts who share a given name; omit if the given name is already unique.")
        public var currentFamilyName: String?
        @Guide(description: "The NEW given (first) name — required whenever the user is asking to rename this contact's first name. Omit to leave the given name unchanged.")
        public var newGivenName: String?
        @Guide(description: "The NEW family (last) name. Omit to leave the family name unchanged.")
        public var newFamilyName: String?
        @Guide(description: "New organization/company. Omit to leave it unchanged.")
        public var newOrganization: String?
        @Guide(description: "Replaces every phone number this contact has. Omit to leave phone numbers unchanged.")
        public var newPhoneNumbers: [String]?
        @Guide(description: "Replaces every email address this contact has. Omit to leave email addresses unchanged.")
        public var newEmails: [String]?
        @Guide(description: "Replaces every postal address this contact has (e.g. they moved), each on one line. Omit to leave addresses unchanged.")
        public var newAddresses: [String]?
        @Guide(description: "Phone numbers to add alongside the ones the contact already has. Omit if none.")
        public var addPhoneNumbers: [String]?
        @Guide(description: "Email addresses to add alongside the ones the contact already has. Omit if none.")
        public var addEmails: [String]?
        @Guide(description: "Postal addresses to add alongside the ones the contact already has, each on one line. Omit if none.")
        public var addAddresses: [String]?
        @Guide(description: "Which contact, when several share this name: N from \"card N of M\" in searchContacts/listContacts' output. Omit when the name is unique.")
        public var card: Int?
        @Guide(description: "true to make the same change to every contact with this name, e.g. when the user says both or all of them. Omit otherwise.")
        public var allCards: Bool?

        public init(currentGivenName: String, currentFamilyName: String? = nil, newGivenName: String? = nil, newFamilyName: String? = nil, newOrganization: String? = nil, newPhoneNumbers: [String]? = nil, newEmails: [String]? = nil,
                    newAddresses: [String]? = nil, addPhoneNumbers: [String]? = nil, addEmails: [String]? = nil, addAddresses: [String]? = nil,
                    card: Int? = nil, allCards: Bool? = nil) {
            self.card = card
            self.allCards = allCards
            self.newAddresses = newAddresses
            self.addPhoneNumbers = addPhoneNumbers
            self.addEmails = addEmails
            self.addAddresses = addAddresses
            self.currentGivenName = currentGivenName
            self.currentFamilyName = currentFamilyName
            self.newGivenName = newGivenName
            self.newFamilyName = newFamilyName
            self.newOrganization = newOrganization
            self.newPhoneNumbers = newPhoneNumbers
            self.newEmails = newEmails
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        let pinned = ContactsAccess.takePin(for: pinKey(arguments))
        let result = ContactsAccess.updateContact(givenName: arguments.currentGivenName, familyName: arguments.currentFamilyName, newGivenName: arguments.newGivenName, newFamilyName: arguments.newFamilyName, newOrganization: arguments.newOrganization, newPhoneNumbers: arguments.newPhoneNumbers, newEmails: arguments.newEmails,
                                                  newAddresses: arguments.newAddresses, addPhoneNumbers: arguments.addPhoneNumbers ?? [],
                                                  addEmails: arguments.addEmails ?? [], addAddresses: arguments.addAddresses ?? [],
                                                  card: arguments.card, allCards: arguments.allCards ?? false, pinned: pinned)
        if let error = result.error {
            return "Error: \(error)"
        }
        guard result.success else {
            return "Error: could not update the contact."
        }
        if result.changed > 1 {
            return "Updated all \(result.changed) contacts named \"\(arguments.currentGivenName)\"."
        }
        return "Updated contact \"\(arguments.currentGivenName)\"" + (arguments.card.map { " (card \($0))" } ?? "") + "."
    }

    fileprivate func pinKey(_ arguments: Arguments) -> String {
        ContactsAccess.pinKey(name, givenName: arguments.currentGivenName, familyName: arguments.currentFamilyName,
                              card: arguments.card, allCards: arguments.allCards ?? false)
    }

    /// This change's rating for its confirmation, from the cards it names: destructive only when a `new…` list takes
    /// something off a card; otherwise an ordinary change, with a reason when the name is shared so the user can tell
    /// which card, or how many, it changes. Nil when the name is unique and nothing is removed.
    static func impact(of arguments: Arguments, on cards: [ContactsAccess.ContactSummary]) -> CallImpact? {
        let removed = cards.compactMap { card -> String? in
            let gone = ContactsAccess.removals(from: card, newPhoneNumbers: arguments.newPhoneNumbers,
                                               newEmails: arguments.newEmails, newAddresses: arguments.newAddresses)
            return gone.isEmpty ? nil : "removes \(gone.joined(separator: ", ")) from \(ContactsAccess.label(card))"
        }
        if !removed.isEmpty { return CallImpact(.destructive, removed.joined(separator: "; ")) }

        let added = (arguments.addPhoneNumbers ?? []) + (arguments.addEmails ?? []) + (arguments.addAddresses ?? [])
        let onlyAdds = !added.isEmpty && arguments.newGivenName == nil && arguments.newFamilyName == nil
            && arguments.newOrganization == nil && arguments.newPhoneNumbers == nil && arguments.newEmails == nil
            && arguments.newAddresses == nil
        let target: String
        if cards.count > 1 {
            target = (cards.count == 2 ? "both contacts" : "all \(cards.count) contacts") + " named \(cards[0].name)"
        } else if let card = cards.first, card.card != nil {
            target = "\(ContactsAccess.label(card)): \(ContactsAccess.details(card))"
        } else {
            return nil
        }
        return CallImpact(.mutate, onlyAdds ? "adds \(added.joined(separator: ", ")) to \(target)" : "changes \(target)")
    }
}

@available(macOS 26.0, *)
extension UpdateContactTool: CallImpactRatedTool {
    public func callImpact(for arguments: GeneratedContent) -> CallImpact? {
        guard let arguments = try? Arguments(arguments),
              let cards = ContactsAccess.resolvedForConfirmation(
                givenName: arguments.currentGivenName, familyName: arguments.currentFamilyName, card: arguments.card,
                allCards: arguments.allCards ?? false, allCardsAllowed: true) else { return nil }
        ContactsAccess.pin(cards.map(\.identifier), for: pinKey(arguments))
        return Self.impact(of: arguments, on: cards)
    }
}

@available(macOS 26.0, *)
struct DeleteContactTool: Tool {
    public static let defaultDescription = "Permanently deletes an existing Contact. Call searchContacts or listContacts FIRST, even if the user already said the contact's full name in their request — never split a name from the conversation yourself into currentGivenName/currentFamilyName, since a full name doesn't always split into given/family the way it looks. Use the exact given/family name shown in that tool's output (each contact's \"[given: ..., family: ...]\" fields). When several contacts share the name, pass card from \"card N of M\" in that output. This cannot be undone."

    public let name = "deleteContact"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "The contact's given (first) name — use the value shown after \"given:\" in searchContacts/listContacts' output, NOT the full composed display name shown before it.")
        public var currentGivenName: String
        @Guide(description: "The contact's family (last) name — use the value shown after \"family:\" in searchContacts/listContacts' output, if any. Only needed to disambiguate contacts who share a given name.")
        public var currentFamilyName: String?
        @Guide(description: "Which contact, when several share this name: N from \"card N of M\" in searchContacts/listContacts' output. Omit when the name is unique.")
        public var card: Int?

        public init(currentGivenName: String, currentFamilyName: String? = nil, card: Int? = nil) {
            self.currentGivenName = currentGivenName
            self.currentFamilyName = currentFamilyName
            self.card = card
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        let result = ContactsAccess.deleteContact(givenName: arguments.currentGivenName, familyName: arguments.currentFamilyName, card: arguments.card,
                                                  pinned: ContactsAccess.takePin(for: pinKey(arguments)))
        if let error = result.error {
            return "Error: \(error)"
        }
        guard result.success else {
            return "Error: could not delete the contact."
        }
        return "Deleted contact \"\(arguments.currentGivenName)\"."
    }

    fileprivate func pinKey(_ arguments: Arguments) -> String {
        ContactsAccess.pinKey(name, givenName: arguments.currentGivenName, familyName: arguments.currentFamilyName,
                              card: arguments.card, allCards: false)
    }

    /// Names the card being deleted, so "card 2" in the confirmation is a person the user can recognize.
    static func impact(on card: ContactsAccess.ContactSummary) -> CallImpact {
        CallImpact(.destructive, "deletes \(ContactsAccess.label(card)): \(ContactsAccess.details(card))")
    }
}

@available(macOS 26.0, *)
extension DeleteContactTool: CallImpactRatedTool {
    public func callImpact(for arguments: GeneratedContent) -> CallImpact? {
        guard let arguments = try? Arguments(arguments),
              let cards = ContactsAccess.resolvedForConfirmation(
                givenName: arguments.currentGivenName, familyName: arguments.currentFamilyName, card: arguments.card,
                allCards: false, allCardsAllowed: false), let card = cards.first else { return nil }
        ContactsAccess.pin([card.identifier], for: pinKey(arguments))
        return Self.impact(on: card)
    }
}

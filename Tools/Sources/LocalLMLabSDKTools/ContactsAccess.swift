import AppKit
import Contacts
import Foundation
import LocalLMLabSDKCore

// Third permission-gated connector (Phase 3, docs/requirements-connectors.md's
// roadmap) — same shape as CalendarAccess/RemindersAccess, but the Contacts
// framework (CNContactStore) rather than EventKit. One difference worth
// tracking: Contacts' authorization is a single all-or-nothing
// `.authorized` state (no separate "full access" tier the way EventKit
// distinguishes `.fullAccess` from a hypothetical partial grant), and its
// usage-description key is plain `NSContactsUsageDescription`, not a
// "FullAccess" variant.
@available(macOS 26.0, *)
enum ContactsAccess {
    /// The SDK's shared store: asking for access, and replacing the store after a grant, are
    /// `SystemPermissions`'s, never this package's.
    static var store: CNContactStore { SystemPermissions.contactStore }

    public static var authorizationStatus: CNAuthorizationStatus {
        CNContactStore.authorizationStatus(for: .contacts)
    }

    public static var isAuthorized: Bool {
        authorizationStatus == .authorized
    }




    public struct ContactSummary: Codable {
        // CNContact.identifier — kept here for any SDK consumer that wants
        // it directly, but NOT what updateContact/deleteContact below use
        // to find a contact (they resolve by given+family name instead —
        // see resolveContacts's doc comment for why, mirroring
        // CalendarAccess/RemindersAccess's identical redesign for the same
        // reasons).
        public var identifier: String
        public var name: String
        // givenName/familyName as CNContact stores them, distinct from
        // `name` above (CNContactFormatter's single composed display
        // string) — a real, observed gap without these: updateContact/
        // deleteContact below take givenName/familyName separately, but a
        // caller only ever seeing the composed `name` string ("Ziggy
        // TestDoNotKeep") has no reliable way to know where the given name
        // ends and the family name begins, especially for names that don't
        // follow "first last." Exposing the actual components lets a
        // caller copy them verbatim instead of guessing a split.
        public var givenName: String
        public var familyName: String?
        public var organization: String?
        public var phoneNumbers: [String]
        public var emails: [String]
        /// Postal addresses, each on one line; nil from code that predates them.
        public var addresses: [String]?
        /// When other contacts have exactly this name: this one's number among them ("card 1 of 2"), counted the way
        /// updateContact and deleteContact count them. Nil when the name is unique. Only in what the tools say; nothing
        /// is written to Contacts.
        public var card: Int? = nil
        public var cardsWithName: Int? = nil
        /// What the 3.1 tools' option groups can set, shown back in listings: each phone number's and email's
        /// label ("mobile", "work"), job title, department, nickname, birthday ("1990-06-04", or "--06-04" without a year)
        /// and links.
        public var phoneLabels: [String]? = nil
        public var emailLabels: [String]? = nil
        public var jobTitle: String? = nil
        public var department: String? = nil
        public var nickname: String? = nil
        public var birthday: String? = nil
        public var urls: [String]? = nil
        /// A developer's options' parts of the line (`ContactOption.describe`).
        public var extras: [String] = []
    }

    /// What the Work, Personal and Links groups set. nil leaves a field as it is; on a change, an empty
    /// string removes it (and `removeBirthday` the birthday). `urls` are added alongside the contact's links.
    struct ContactDetails: Equatable {
        var jobTitle: String?
        var department: String?
        var nickname: String?
        var middleName: String?
        var birthday: DateComponents?
        var removeBirthday = false
        var urls: [String] = []
    }

    /// The labels a phone number, email or address may start with when the Labels group is on ("mobile: 415-555-0199").
    static let labelNames: [String: String] = [
        "mobile": CNLabelPhoneNumberMobile, "cell": CNLabelPhoneNumberMobile, "iphone": CNLabelPhoneNumberiPhone,
        "main": CNLabelPhoneNumberMain, "home": CNLabelHome, "work": CNLabelWork, "school": CNLabelSchool, "other": CNLabelOther,
    ]

    /// `text`'s label and value: "work: 415-555-0177" is (CNLabelWork, "415-555-0177"). Without a known label first,
    /// `fallback` and the whole text.
    static func labeled(_ text: String, fallback: String) -> (label: String, value: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let colon = trimmed.firstIndex(of: ":"),
              let label = labelNames[trimmed[..<colon].trimmingCharacters(in: .whitespaces).lowercased()] else {
            return (fallback, trimmed)
        }
        return (label, trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespaces))
    }

    /// `texts` without their labels, for comparing with what a card has.
    static func unlabeled(_ texts: [String]?) -> [String]? {
        texts?.map { labeled($0, fallback: "").value }
    }

    // Not Sendable (CNKeyDescriptor doesn't conform), but immutable and only
    // ever read, never mutated, so safe to share the same way as `store`.
    //
    // CNContactFormatter.descriptorForRequiredKeys(for:) MUST be included
    // here, not just the individual name-component keys — CNContactFormatter
    // reads keys like middleName/namePrefix internally to compose a full
    // name, and unlike EventKit, CNContact raises an uncaught NSException
    // (not a Swift Error) if code reads a property that wasn't in
    // keysToFetch. Found the hard way: summarize(_:) crashed the whole
    // chooser process (SIGABRT, -[CNContact middleName] inside
    // CNContactFormatter.string(from:style:)) because givenName/familyName
    // alone aren't sufficient for the formatter's internal needs.
    /// Every fetch's keys: ours, and the ones developers' options declared, since reading or writing a key
    /// that wasn't fetched raises an exception.
    private static var keysToFetch: [CNKeyDescriptor] { baseKeys + ContactOptionRegistry.keys.map { $0 as CNKeyDescriptor } }

    nonisolated(unsafe) private static let baseKeys: [CNKeyDescriptor] = [
        CNContactIdentifierKey as CNKeyDescriptor,
        CNContactGivenNameKey as CNKeyDescriptor,
        CNContactFamilyNameKey as CNKeyDescriptor,
        CNContactOrganizationNameKey as CNKeyDescriptor,
        CNContactPhoneNumbersKey as CNKeyDescriptor,
        CNContactEmailAddressesKey as CNKeyDescriptor,
        CNContactPostalAddressesKey as CNKeyDescriptor,
        // Read and written by the 3.1 option groups; a change writes them on the fetched copy, which raises an
        // exception for a key that wasn't fetched.
        CNContactJobTitleKey as CNKeyDescriptor,
        CNContactDepartmentNameKey as CNKeyDescriptor,
        CNContactNicknameKey as CNKeyDescriptor,
        CNContactMiddleNameKey as CNKeyDescriptor,
        CNContactBirthdayKey as CNKeyDescriptor,
        CNContactUrlAddressesKey as CNKeyDescriptor,
        CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
    ]

    private static func summarize(_ contact: CNContact) -> ContactSummary {
        let name = CNContactFormatter.string(from: contact, style: .fullName)
            ?? "(unnamed contact)"
        return ContactSummary(
            identifier: contact.identifier,
            name: name,
            givenName: contact.givenName,
            familyName: contact.familyName.isEmpty ? nil : contact.familyName,
            organization: contact.organizationName.isEmpty ? nil : contact.organizationName,
            phoneNumbers: contact.phoneNumbers.map { $0.value.stringValue },
            emails: contact.emailAddresses.map { $0.value as String },
            addresses: contact.postalAddresses.map { oneLine($0.value) },
            phoneLabels: contact.phoneNumbers.map { labelName($0.label) },
            emailLabels: contact.emailAddresses.map { labelName($0.label) },
            jobTitle: contact.jobTitle.isEmpty ? nil : contact.jobTitle,
            department: contact.departmentName.isEmpty ? nil : contact.departmentName,
            nickname: contact.nickname.isEmpty ? nil : contact.nickname,
            birthday: contact.birthday.map(birthdayText),
            urls: contact.urlAddresses.isEmpty ? nil : contact.urlAddresses.map { $0.value as String },
            extras: ContactOptionRegistry.describers.compactMap { $0.describe?(contact) }
        )
    }

    /// "mobile", "work", "main": a label as a person says it; empty for none.
    static func labelName(_ label: String?) -> String {
        guard let label else { return "" }
        return CNLabeledValue<NSString>.localizedString(forLabel: label).lowercased()
    }

    /// "1990-06-04", or "--06-04" for a birthday without a year.
    static func birthdayText(_ day: DateComponents) -> String {
        let month = String(format: "%02d", day.month ?? 0), date = String(format: "%02d", day.day ?? 0)
        return day.year.map { "\($0)-\(month)-\(date)" } ?? "--\(month)-\(date)"
    }

    /// Job title, department, nickname, middle name, birthday and links onto `contact`; nil fields are left as they are.
    static func apply(_ details: ContactDetails, to contact: CNMutableContact) {
        if let jobTitle = details.jobTitle { contact.jobTitle = jobTitle }
        if let department = details.department { contact.departmentName = department }
        if let nickname = details.nickname { contact.nickname = nickname }
        if let middleName = details.middleName { contact.middleName = middleName }
        if let birthday = details.birthday { contact.birthday = birthday }
        if details.removeBirthday { contact.birthday = nil }
        let have = Set(contact.urlAddresses.map { ($0.value as String).lowercased() })
        contact.urlAddresses += details.urls.filter { !have.contains($0.lowercased()) }
            .map { CNLabeledValue(label: CNLabelURLAddressHomePage, value: $0 as NSString) }
    }

    /// "12 Elm Street, Springfield, IL 62701, United States".
    static func oneLine(_ address: CNPostalAddress) -> String {
        CNPostalAddressFormatter.string(from: address, style: .mailingAddress)
            .split(whereSeparator: \.isNewline).joined(separator: ", ")
    }

    /// A postal address from the one line a model writes: split into street, city, state, postal code and country where
    /// the system's address detector recognizes them, else kept whole as the street, so nothing the user said is lost.
    static func postalAddress(from text: String) -> CNPostalAddress {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = CNMutablePostalAddress()
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.address.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        if let match = detector?.firstMatch(in: text, range: range), match.range == range,
           let parts = match.addressComponents, let street = parts[.street], !street.isEmpty {
            address.street = street
            address.city = parts[.city] ?? ""
            address.state = parts[.state] ?? ""
            address.postalCode = parts[.zip] ?? ""
            address.country = parts[.country] ?? ""
        } else {
            address.street = text
        }
        return address
    }

    private static func labeled(_ addresses: [String], labels: Bool = false) -> [CNLabeledValue<CNPostalAddress>] {
        addresses.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.map { text in
            let (label, value) = labels ? labeled(text, fallback: CNLabelHome) : (CNLabelHome, text)
            return CNLabeledValue(label: label, value: postalAddress(from: value))
        }
    }

    private static func phones(_ numbers: [String], labels: Bool) -> [CNLabeledValue<CNPhoneNumber>] {
        numbers.map { text in
            let (label, value) = labels ? labeled(text, fallback: CNLabelPhoneNumberMain) : (CNLabelPhoneNumberMain, text)
            return CNLabeledValue(label: label, value: CNPhoneNumber(stringValue: value))
        }
    }

    private static func emailValues(_ emails: [String], labels: Bool) -> [CNLabeledValue<NSString>] {
        emails.map { text in
            let (label, value) = labels ? labeled(text, fallback: CNLabelHome) : (CNLabelHome, text)
            return CNLabeledValue(label: label, value: value as NSString)
        }
    }

    /// How many contacts already have exactly this given and family name (case-insensitive): `addContact` says so, since
    /// a change asked as a new contact leaves two.
    public static func countContacts(givenName: String, familyName: String?) -> Int {
        sameName(givenName: givenName, familyName: familyName).count
    }

    /// Contacts with exactly this given and family name; no family name matches only contacts without one.
    private static func sameName(givenName: String, familyName: String?) -> [CNContact] {
        let family = familyName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        return contacts(matchingGivenName: givenName, familyName: nil).filter {
            $0.familyName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == family
        }
    }

    // Synchronous — like CalendarAccess.upcomingEvents, CNContactStore's
    // fetch APIs (as opposed to requestAccess) are not async, so
    // LocalToolServer's handler doesn't need to bridge into Swift
    // concurrency for this part (unlike RemindersAccess.upcomingReminders,
    // which does).
    public static func search(query: String, limit: Int) -> [ContactSummary] {
        let clampedLimit = max(1, min(limit, 50))
        let predicate: NSPredicate = switch queryKind(query) {
        case .email: CNContact.predicateForContacts(matchingEmailAddress: query)
        case .phone: CNContact.predicateForContacts(matching: CNPhoneNumber(stringValue: query))
        case .name: CNContact.predicateForContacts(matchingName: query)
        }
        guard var matches = try? store.unifiedContacts(matching: predicate, keysToFetch: keysToFetch) else {
            return []
        }
        if matches.isEmpty, queryKind(query) == .name { matches = foldedNameMatches(query) }
        return numbered(matches.prefix(clampedLimit).map(summarize), cards: cardOrder)
    }

    /// A name search with accents and letters such as Ø and Ł read as plain Latin: "Zoe Orsted" finds Zoë
    /// Ørsted-Nakamura, which Contacts' own name search didn't. Every word of the
    /// query must start a word of the name or the organization. Only after Contacts found nothing.
    static func foldedNameMatches(_ query: String) -> [CNContact] {
        let words = folded(query).split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        guard !words.isEmpty else { return [] }
        var found: [CNContact] = []
        let request = CNContactFetchRequest(keysToFetch: keysToFetch)
        try? store.enumerateContacts(with: request) { contact, stop in
            let name = folded([contact.givenName, contact.familyName, contact.organizationName]
                .joined(separator: " ")).split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            if words.allSatisfy({ word in name.contains { $0.hasPrefix(word) } }) { found.append(contact) }
            if found.count >= 50 { stop.pointee = true }
        }
        return found
    }

    /// `text` lowercased, in plain Latin letters ("Ørsted" → "orsted").
    static func folded(_ text: String) -> String {
        (text.applyingTransform(StringTransform("Latin-ASCII"), reverse: false) ?? text).lowercased()
    }

    enum QueryKind: Equatable { case name, email, phone }

    /// What a search is for, by its form: an email address (has an @), a phone number (at least five digits and
    /// nothing but digits, spaces and + ( ) - .), or else a name. "Whose number is 555-0134?" searches numbers.
    static func queryKind(_ query: String) -> QueryKind {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("@"), !trimmed.contains(" ") { return .email }
        let digits = trimmed.filter(\.isNumber).count
        if digits >= 5, trimmed.allSatisfy({ $0.isNumber || " +()-.".contains($0) }) { return .phone }
        return .name
    }

    /// Contacts sharing a name, in the order they're numbered: by identifier, which stays the same between calls.
    static func inCardOrder(_ contacts: [CNContact]) -> [CNContact] {
        contacts.sorted { $0.identifier < $1.identifier }
    }

    private static func cardOrder(givenName: String, familyName: String?) -> [String] {
        inCardOrder(sameName(givenName: givenName, familyName: familyName)).map(\.identifier)
    }

    /// Numbers the contacts that share a name in `summaries` ("card 1 of 2") and lists them in that order, in the places
    /// they already had. `cards` gives every identifier with that name in card order, so a card past the limit still
    /// counts.
    static func numbered(_ summaries: [ContactSummary], cards: (String, String?) -> [String]) -> [ContactSummary] {
        let key = { (s: ContactSummary) in "\(s.givenName.lowercased())\u{1}\((s.familyName ?? "").lowercased())" }
        var result = summaries
        for indices in Dictionary(grouping: summaries.indices, by: { key(summaries[$0]) }).values where indices.count > 1 {
            let first = summaries[indices[0]]
            let order = cards(first.givenName, first.familyName)
            let position = { (s: ContactSummary) in order.firstIndex(of: s.identifier) ?? order.count }
            let sorted = indices.map { summaries[$0] }.sorted { position($0) < position($1) }
            for (index, var summary) in zip(indices, sorted) {
                if let found = order.firstIndex(of: summary.identifier) {
                    summary.card = found + 1
                    summary.cardsWithName = order.count
                }
                result[index] = summary
            }
        }
        return result
    }

    public static func list(limit: Int) -> [ContactSummary] {
        let clampedLimit = max(1, min(limit, 200))
        let request = CNContactFetchRequest(keysToFetch: keysToFetch)
        request.sortOrder = .givenName

        var results: [ContactSummary] = []
        try? store.enumerateContacts(with: request) { contact, stop in
            results.append(summarize(contact))
            if results.count >= clampedLimit {
                stop.pointee = true
            }
        }
        return numbered(results, cards: cardOrder)
    }

    public struct MutateContactResult {
        public var success: Bool
        public var error: String?
        /// How many contacts were changed: more than one when `allCards` changed every contact with the name.
        public var changed = 1
        /// The new contact's identifier, from `addContact`.
        public var identifier: String? = nil
    }

    // Full Access only (see LocalToolServer.swift's dispatch, the real
    // enforcement point). Unlike Calendar/Reminders (which already had an
    // add-new tool before Full Access existed), Contacts had no write path
    // at all until this — addContact/updateContact/deleteContact all arrive
    // together as part of the same Full Access capability, via CNSaveRequest
    // (Contacts' mutation API — distinct in shape from EventKit's
    // save(_:span:commit:)/remove(_:span:commit:)). phoneNumbers/emails, when
    // provided, wholesale-replace whatever the contact already has — a
    // labeled add-one-more-alongside-existing operation isn't exposed, to
    // keep the tool's arguments simple.
    public static func addContact(givenName: String, familyName: String, organization: String?, phoneNumbers: [String], emails: [String],
                                  addresses: [String] = []) -> MutateContactResult {
        addContact(givenName: givenName, familyName: familyName, organization: organization, phoneNumbers: phoneNumbers, emails: emails,
                   addresses: addresses, labels: false, details: ContactDetails())
    }

    /// `labels`: phone numbers, emails and addresses may start with their label ("work: …", the Labels group).
    static func addContact(givenName: String, familyName: String, organization: String?, phoneNumbers: [String], emails: [String],
                           addresses: [String], labels: Bool, details: ContactDetails,
                           extras: ((CNMutableContact) -> String?)? = nil) -> MutateContactResult {
        let contact = CNMutableContact()
        contact.givenName = givenName
        contact.familyName = familyName
        if let organization { contact.organizationName = organization }
        contact.phoneNumbers = phones(phoneNumbers, labels: labels)
        contact.emailAddresses = emailValues(emails, labels: labels)
        contact.postalAddresses = labeled(addresses, labels: labels)
        apply(details, to: contact)
        if let refused = extras?(contact) { return MutateContactResult(success: false, error: refused) }

        let request = CNSaveRequest()
        request.add(contact, toContainerWithIdentifier: nil)
        do {
            try store.execute(request)
            return MutateContactResult(success: true, error: nil, identifier: contact.identifier)
        } catch {
            return MutateContactResult(success: false, error: error.localizedDescription)
        }
    }

    /// Which card a contact is among those with its name ("card 3 of 3"), or nil when the name is unique or it isn't found.
    public static func cardNumber(of identifier: String, givenName: String, familyName: String?) -> (card: Int, of: Int)? {
        let order = cardOrder(givenName: givenName, familyName: familyName)
        guard order.count > 1, let index = order.firstIndex(of: identifier) else { return nil }
        return (index + 1, order.count)
    }

    // Finds contacts with an exact (case-insensitive) given-name match,
    // optionally narrowed by family name. Backs updateContact/deleteContact's
    // name-based lookup below — see CalendarAccess.resolveOneEvent's doc
    // comment in CalendarAccess.swift for the original reasoning (opaque
    // identifiers proved unreliable for the model to copy across two tool
    // calls); the same fix applies here. Uses
    // CNContact.predicateForContacts(matchingName:) as a broad pre-filter
    // (the standard CNContactStore search entry point, already used by
    // search() above), then narrows to an exact givenName match — and
    // familyName too, if given — since that predicate matches loosely
    // across several name-shaped fields, not just givenName.
    private static func contacts(matchingGivenName givenName: String, familyName: String?) -> [CNContact] {
        let normalizedGiven = givenName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedFamily = familyName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let predicate = CNContact.predicateForContacts(matchingName: givenName)
        guard let candidates = try? store.unifiedContacts(matching: predicate, keysToFetch: keysToFetch) else {
            return []
        }
        return candidates.filter { contact in
            guard contact.givenName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedGiven else {
                return false
            }
            guard let normalizedFamily else { return true }
            return contact.familyName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedFamily
        }
    }

    struct LookupError: Error { var message: String }

    // Name collisions are common enough in a real address book (multiple
    // "John Smith"s, family members sharing a last name) that this
    // disambiguation error will fire more often here than the equivalent
    // in CalendarAccess/RemindersAccess — an accepted, honest tradeoff, not
    // a design flaw: the error message itself tells the caller how to
    // narrow it down.
    //
    // When several contacts share exactly one name, `card` picks one by the number searchContacts and listContacts
    // show ("card 1 of 2"), and `allCards` (update only) takes every one; without either, the error lists each card
    // with its details so the model can ask or pick without searching again.
    //
    // `pinned` holds the cards the user's confirmation named (`pin(_:for:)`): those are the ones changed, even if a
    // same-name card was added while the user decided.
    private static func resolveContacts(givenName: String, familyName: String?, card: Int?, allCards: Bool,
                                        allCardsAllowed: Bool, pinned: [String]? = nil) -> Result<[CNContact], LookupError> {
        pick(from: inCardOrder(contacts(matchingGivenName: givenName, familyName: familyName)), givenName: givenName,
             familyName: familyName, card: card, allCards: allCards, allCardsAllowed: allCardsAllowed, pinned: pinned)
    }

    static func pick(from matches: [CNContact], givenName: String, familyName: String?, card: Int?, allCards: Bool,
                             allCardsAllowed: Bool, pinned: [String]?) -> Result<[CNContact], LookupError> {
        let fullName = [givenName, familyName].compactMap { $0 }.joined(separator: " ")
        if matches.isEmpty {
            return .failure(LookupError(message: "No contact named \"\(fullName)\" found. Check searchContacts or listContacts for the exact name."))
        }
        let names = Set(matches.map { "\($0.givenName)\u{1}\($0.familyName)".lowercased() })
        if names.count > 1 {
            return .failure(LookupError(message: "Found \(matches.count) contacts named \"\(fullName)\" — can't tell which one you mean. Include the family name to narrow it down, or use searchContacts for the exact match."))
        }
        if let pinned {
            let kept = matches.filter { pinned.contains($0.identifier) }
            guard kept.count == pinned.count else {
                return .failure(LookupError(message: "The contacts named \"\(fullName)\" changed while the user was being asked, so nothing was changed. Search again, and ask the user again if it's still unclear which one they mean."))
            }
            return .success(kept)
        }
        if let card {
            // Range first: `card - 1` traps for Int.min, which a model's -9223372036854775807 decodes to.
            guard card >= 1, card <= matches.count else {
                return .failure(LookupError(message: "There's no card \(card): \(matches.count) contact\(matches.count == 1 ? " is" : "s are") named \"\(fullName)\"."))
            }
            return .success([matches[card - 1]])
        }
        if matches.count == 1 || (allCards && allCardsAllowed) {
            return .success(matches)
        }
        let cards = matches.enumerated().map { "card \($0.offset + 1) — \(details(summarize($0.element)))" }
        let choice = allCardsAllowed ? "Pass card (1 to \(matches.count)) for one of them, or allCards: true to change every one."
            : "Pass card (1 to \(matches.count)) for the one to delete."
        return .failure(LookupError(message: "Found \(matches.count) contacts named \"\(fullName)\": \(cards.joined(separator: "; ")). \(choice) If you can't tell which one the user means, ask them."))
    }

    /// The contacts a change or delete names, numbered as the tools number them, for its confirmation; nil when it names
    /// none (the call itself says why).
    static func resolvedForConfirmation(givenName: String, familyName: String?, card: Int?, allCards: Bool,
                                        allCardsAllowed: Bool) -> [ContactSummary]? {
        let matches = inCardOrder(contacts(matchingGivenName: givenName, familyName: familyName))
        guard case .success(let found) = pick(from: matches, givenName: givenName, familyName: familyName, card: card,
                                               allCards: allCards, allCardsAllowed: allCardsAllowed, pinned: nil) else { return nil }
        return found.map { contact in
            var summary = summarize(contact)
            if matches.count > 1, let index = matches.firstIndex(where: { $0.identifier == contact.identifier }) {
                summary.card = index + 1
                summary.cardsWithName = matches.count
            }
            return summary
        }
    }

    private static let pinLock = NSLock()
    nonisolated(unsafe) private static var pins: [String: [String]] = [:]

    /// One call's key for `pin(_:for:)`: the tool and the arguments that pick its cards.
    static func pinKey(_ tool: String, givenName: String, familyName: String?, card: Int?, allCards: Bool) -> String {
        [tool, givenName.lowercased(), (familyName ?? "").lowercased(), card.map(String.init) ?? "", String(allCards)]
            .joined(separator: "\u{1}")
    }

    /// Keeps the cards a confirmation named, set when the call is rated and taken when it runs.
    static func pin(_ identifiers: [String], for key: String) {
        pinLock.withLock {
            if pins.count >= 64 { pins.removeAll() }   // calls that were declined leave theirs
            pins[key] = identifiers
        }
    }

    static func takePin(for key: String) -> [String]? {
        pinLock.withLock { pins.removeValue(forKey: key) }
    }

    /// What a `new…` list would take off a card: the entries it has now that the list leaves out.
    static func removals(from card: ContactSummary, newPhoneNumbers: [String]?, newEmails: [String]?,
                         newAddresses: [String]?) -> [String] {
        let digits = { (number: String) in number.filter(\.isNumber) }
        var removed: [String] = []
        if let newPhoneNumbers {
            let kept = Set(newPhoneNumbers.map(digits))
            removed += card.phoneNumbers.filter { !kept.contains(digits($0)) }
        }
        if let newEmails {
            let kept = Set(newEmails.map { $0.lowercased() })
            removed += card.emails.filter { !kept.contains($0.lowercased()) }
        }
        if let newAddresses {
            let kept = Set(newAddresses.map { oneLine(postalAddress(from: $0)).lowercased() })
            removed += (card.addresses ?? []).filter { !kept.contains($0.lowercased()) }
        }
        return removed
    }

    /// "Lee Park (card 2 of 2)", or "Lee Park" when the name is unique.
    static func label(_ card: ContactSummary) -> String {
        guard let number = card.card, let of = card.cardsWithName else { return card.name }
        return "\(card.name) (card \(number) of \(of))"
    }

    /// A contact's phone numbers, emails and addresses on one line, for telling same-name cards apart.
    static func details(_ contact: ContactSummary) -> String {
        let parts = contact.phoneNumbers + contact.emails + (contact.addresses ?? [])
            + [contact.organization].compactMap { $0 }
        return parts.isEmpty ? "no phone, email or address" : parts.joined(separator: ", ")
    }

    // Full Access only (see LocalToolServer.swift's dispatch, the real
    // enforcement point). Resolves the contact by givenName(+familyName) —
    // not identifier, see resolveContacts above. newGivenName/
    // newFamilyName/etc. are all optional: nil means "leave this
    // unchanged." newPhoneNumbers/newEmails, when provided, wholesale-
    // replace whatever the contact already has — a labeled
    // add-one-more-alongside-existing operation isn't exposed, to keep the
    // tool's arguments simple.
    /// `add…` lists go alongside what the contact has, keeping its labels; `new…` lists replace it. A number, email or
    /// address the contact already has isn't added twice.
    public static func updateContact(givenName: String, familyName: String?, newGivenName: String?, newFamilyName: String?, newOrganization: String?, newPhoneNumbers: [String]?, newEmails: [String]?,
                                     newAddresses: [String]? = nil, addPhoneNumbers: [String] = [], addEmails: [String] = [],
                                     addAddresses: [String] = [], card: Int? = nil, allCards: Bool = false,
                                     pinned: [String]? = nil) -> MutateContactResult {
        updateContact(givenName: givenName, familyName: familyName, newGivenName: newGivenName, newFamilyName: newFamilyName,
                      newOrganization: newOrganization, newPhoneNumbers: newPhoneNumbers, newEmails: newEmails, newAddresses: newAddresses,
                      addPhoneNumbers: addPhoneNumbers, addEmails: addEmails, addAddresses: addAddresses, card: card, allCards: allCards,
                      pinned: pinned, labels: false, details: ContactDetails())
    }

    /// `labels`: phone numbers, emails and addresses may start with their label (the Labels group); an `add…` entry the
    /// contact already has then takes the new label ("mark the 0166 number as mobile"). `details`: the Work, Personal
    /// and Links groups' fields.
    static func updateContact(givenName: String, familyName: String?, newGivenName: String?, newFamilyName: String?, newOrganization: String?,
                              newPhoneNumbers: [String]?, newEmails: [String]?, newAddresses: [String]?, addPhoneNumbers: [String],
                              addEmails: [String], addAddresses: [String], card: Int?, allCards: Bool, pinned: [String]?,
                              labels: Bool, details: ContactDetails, extras: ((CNMutableContact) -> String?)? = nil) -> MutateContactResult {
        let found: [CNContact]
        switch resolveContacts(givenName: givenName, familyName: familyName, card: card, allCards: allCards, allCardsAllowed: true,
                               pinned: pinned) {
        case .success(let contacts): found = contacts
        case .failure(let error): return MutateContactResult(success: false, error: error.message)
        }
        let request = CNSaveRequest()
        for existing in found {
            guard let mutable = existing.mutableCopy() as? CNMutableContact else {
                return MutateContactResult(success: false, error: "Could not prepare the contact for editing.")
            }
            if let newGivenName { mutable.givenName = newGivenName }
            if let newFamilyName { mutable.familyName = newFamilyName }
            if let newOrganization { mutable.organizationName = newOrganization }
            if let newPhoneNumbers { mutable.phoneNumbers = phones(newPhoneNumbers, labels: labels) }
            if let newEmails { mutable.emailAddresses = emailValues(newEmails, labels: labels) }
            if let newAddresses { mutable.postalAddresses = labeled(newAddresses, labels: labels) }
            let digits = { (number: String) in number.filter(\.isNumber) }
            // An entry the contact already has isn't added twice; given with a label, it takes that label instead.
            for text in addPhoneNumbers {
                let (label, value) = labels ? labeled(text, fallback: "") : ("", text)
                if let index = mutable.phoneNumbers.firstIndex(where: { digits($0.value.stringValue) == digits(value) }) {
                    if !label.isEmpty { mutable.phoneNumbers[index] = mutable.phoneNumbers[index].settingLabel(label) }
                } else {
                    mutable.phoneNumbers.append(CNLabeledValue(label: label.isEmpty ? CNLabelPhoneNumberMain : label,
                                                               value: CNPhoneNumber(stringValue: value)))
                }
            }
            for text in addEmails {
                let (label, value) = labels ? labeled(text, fallback: "") : ("", text)
                if let index = mutable.emailAddresses.firstIndex(where: { ($0.value as String).lowercased() == value.lowercased() }) {
                    if !label.isEmpty { mutable.emailAddresses[index] = mutable.emailAddresses[index].settingLabel(label) }
                } else {
                    mutable.emailAddresses.append(CNLabeledValue(label: label.isEmpty ? CNLabelHome : label, value: value as NSString))
                }
            }
            let haveAddresses = Set(mutable.postalAddresses.map { oneLine($0.value).lowercased() })
            mutable.postalAddresses += labeled(addAddresses, labels: labels).filter { !haveAddresses.contains(oneLine($0.value).lowercased()) }
            apply(details, to: mutable)
            if let refused = extras?(mutable) { return MutateContactResult(success: false, error: refused) }
            request.update(mutable)
        }
        do {
            try store.execute(request)
            return MutateContactResult(success: true, error: nil, changed: found.count)
        } catch {
            return MutateContactResult(success: false, error: error.localizedDescription)
        }
    }

    // Resolves the contact by givenName(+familyName), same reasoning as
    // updateContact above.
    public static func deleteContact(givenName: String, familyName: String?, card: Int? = nil,
                                     pinned: [String]? = nil) -> MutateContactResult {
        let existing: CNContact
        switch resolveContacts(givenName: givenName, familyName: familyName, card: card, allCards: false, allCardsAllowed: false,
                               pinned: pinned) {
        case .success(let contacts): existing = contacts[0]
        case .failure(let error): return MutateContactResult(success: false, error: error.message)
        }
        guard let mutable = existing.mutableCopy() as? CNMutableContact else {
            return MutateContactResult(success: false, error: "Could not prepare the contact for deletion.")
        }
        let request = CNSaveRequest()
        request.delete(mutable)
        do {
            try store.execute(request)
            return MutateContactResult(success: true, error: nil)
        } catch {
            return MutateContactResult(success: false, error: error.localizedDescription)
        }
    }
}

/// The keys and describers of developers' options on the Contacts plug-in, read by every fetch and
/// listing. Registering only adds (an option of the same id replaces its earlier self): a plug-in made later without
/// options mustn't drop keys an earlier one's option writes, since writing a key that wasn't fetched raises, and an
/// extra key fetched costs nothing.
enum ContactOptionRegistry {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var _options: [String: ContactOption] = [:]

    static func register(_ options: [ContactOption]) {
        lock.withLock { for option in options { _options[option.id] = option } }
    }
    static var keys: [String] { lock.withLock { Array(Set(_options.values.flatMap(\.keys))).sorted() } }
    static var describers: [ContactOption] {
        lock.withLock { _options.values.filter { $0.describe != nil }.sorted { $0.id < $1.id } }
    }
}


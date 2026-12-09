import Contacts
import Foundation
import FoundationModels
import Testing
import LocalLMLabSDKCore
@testable import LocalLMLabSDKTools

// Contacts' option groups. The requests are the made-up Contacts set (examples/tool-matcher-eval
// Fixtures/system-requests.json), each with the groups its call needs.

private let contactRequests: [(String, Set<String>)] = [
    ("What's Sam Lee's phone number?", []),
    ("Add Taylor Brooks, 415-555-0188.", []),
    ("Add Morgan Diaz with email morgan@example.com and phone 650-555-0123.", []),
    ("Add Riley Chen from Acme Corp.", []),
    ("Add Jamie Park, mobile 415-555-0199, work email jamie@acme.example.", ["labels"]),
    ("Add Casey Wu, she's a product manager in Design at Acme.", ["work"]),
    ("Add my cousin Robert 'Bobby' Nguyen, born June 4 1990.", ["personal"]),
    ("Add Avery Kim, website avery.example.com.", ["links"]),
    ("Add Quinn Rivera, work number 415-555-0177, mobile 415-555-0166.", ["labels"]),
    ("Add Elena María García López.", ["personal"]),
    ("Change Sam Lee's number to 415-555-0111.", []),
    ("Add Jamie's work number 415-555-0144.", ["labels"]),
    ("Mark Quinn's 0166 number as mobile.", ["labels"]),
    ("Set Alex's birthday to March 3.", ["personal"]),
    ("Casey is now Director of Design.", ["work"]),
    ("Add Bobby as a nickname for Robert Nguyen.", ["personal"]),
    ("Add Avery's LinkedIn https://linkedin.example/avery.", ["links"]),
    ("Rename Jordan Smith to Jordan Smith-Hale.", []),
]

private func picked(_ text: String) -> Set<String> {
    Set(ContactGroups.all().filter { $0.isPicked(by: text) }.map(\.id))
}

@Test func contactsGroupsArePickedForEveryRequestThatNeedsThem() {
    for (request, needed) in contactRequests {
        #expect(needed.isSubset(of: picked(request)), "\(request): picked \(picked(request).sorted())")
    }
    #expect(picked("Add Taylor Brooks, 415-555-0188.").isEmpty)
    #expect(picked("Change Sam Lee's number to 415-555-0111.").isEmpty)
}

/// The schema's argument names, from its JSON.
private func arguments(_ tool: any Tool) throws -> Set<String> {
    let data = try JSONEncoder().encode(tool.parameters)
    let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    return Set(((object?["properties"] as? [String: Any]) ?? [:]).keys)
}

private func tools(_ groups: Set<String>) -> [String: any Tool] {
    Dictionary(uniqueKeysWithValues: ContactTools(groups: groups).tools().map { ($0.name, $0) })
}

private let allGroups = Set(ContactGroups.all().map(\.id))

@Test func contactsCoreKeepsItsToolsAndArguments() throws {
    let core = tools([])
    #expect(ContactsPlugin().makeTools().map(\.name) == ["searchContacts", "listContacts", "addContact", "updateContact", "deleteContact"])
    // Search and list are 3.0's own tools.
    #expect(core["searchContacts"] is SearchContactsTool && core["listContacts"] is ListContactsTool)
    // Delete takes 3.0's arguments and wording, with the SDK's approval check in place of its own pin (§7.15).
    #expect(core["deleteContact"] is ContactDeleteTool)
    #expect(core["deleteContact"]!.description == DeleteContactTool.defaultDescription)
    #expect(try arguments(core["addContact"]!) == ["givenName", "familyName", "organization", "phoneNumbers", "emails", "addresses"])
    #expect(try arguments(core["updateContact"]!) == ["currentGivenName", "currentFamilyName", "newGivenName", "newFamilyName", "newOrganization",
                                                      "newPhoneNumbers", "newEmails", "newAddresses", "addPhoneNumbers", "addEmails",
                                                      "addAddresses", "card", "allCards"])
    // The change keeps its per-call confirmation.
    #expect(core["updateContact"] is CallImpactRatedTool)
    #expect(core["addContact"]!.description.hasPrefix(String(AddContactTool.defaultDescription.prefix { $0 != "." })))
    #expect(core["updateContact"]!.description.hasPrefix("Modifies an existing Contact — name, organization, and/or phone numbers/emails."))
}

@Test func eachContactGroupAddsItsArgumentsToAddAndChangeOnly() throws {
    let all = tools(allGroups)
    #expect(try arguments(all["addContact"]!) == ["givenName", "familyName", "organization", "phoneNumbers", "emails", "addresses",
                                                  "jobTitle", "department", "middleName", "nickname", "birthday", "urls"])
    #expect(try arguments(all["updateContact"]!).isSuperset(of: ["jobTitle", "department", "middleName", "nickname", "birthday", "addUrls"]))
    // Labels add no argument: each entry may start with its label.
    #expect(try arguments(tools(["labels"])["addContact"]!) == ["givenName", "familyName", "organization", "phoneNumbers", "emails", "addresses"])
    #expect(tools(["labels"])["addContact"]!.description.contains("saved as \"main\"") == false)
    #expect(tools([])["addContact"]!.description.contains("saved as \"main\""))
}

@Test func whatAContactToolCantDoIsSaidOnlyWhileItsGroupIsAway() {
    let core = tools([])
    #expect(core["addContact"]!.description.contains("It can't set a birthday, nickname or middle name, a job title or department or links"))
    let all = tools(allGroups)
    for name in ["addContact", "updateContact"] {
        #expect(!all[name]!.description.contains("can't"))
        #expect(all[name]!.description.contains("Notes and groups aren't available"))
    }
    let first = all["updateContact"]!.description.prefix { $0 != "." }
    #expect(first.contains("job title") && first.contains("links") && first.count <= 140, "\(first.count): \(first)")
}

@Test func aLabelLeadsItsEntry() {
    #expect(ContactsAccess.labeled("mobile: 415-555-0199", fallback: CNLabelPhoneNumberMain) == (CNLabelPhoneNumberMobile, "415-555-0199"))
    #expect(ContactsAccess.labeled("Work:jamie@acme.example", fallback: CNLabelHome) == (CNLabelWork, "jamie@acme.example"))
    #expect(ContactsAccess.labeled("415-555-0199", fallback: CNLabelPhoneNumberMain) == (CNLabelPhoneNumberMain, "415-555-0199"))
    // A colon that isn't after a label stays in the value.
    #expect(ContactsAccess.labeled("Suite 5: 1 Main St", fallback: CNLabelHome) == (CNLabelHome, "Suite 5: 1 Main St"))
    #expect(ContactsAccess.unlabeled(["cell: 415", "x@y.z"]) == ["415", "x@y.z"])
}

@Test func aBirthdayIsARealDayWithOrWithoutItsYear() {
    #expect(ContactEdits.birthday("1990-06-04") == DateComponents(year: 1990, month: 6, day: 4))
    #expect(ContactEdits.birthday("03-03") == DateComponents(month: 3, day: 3))
    #expect(ContactEdits.birthday("--02-29") == DateComponents(month: 2, day: 29))
    #expect(ContactEdits.birthday("2026-02-30") == nil)
    #expect(ContactEdits.birthday("June 4") == nil)
    #expect(ContactsAccess.birthdayText(DateComponents(month: 3, day: 3)) == "--03-03")
}

@Test func aContactGroupsBadValueIsRefused() {
    func details(_ values: [String: MCPValue], update: Bool = false) -> Result<ContactsAccess.ContactDetails, CalendarEdits.Failure> {
        ContactEdits.details(ToolArgumentValues(values: values), groups: allGroups, update: update)
    }
    if case .success = details(["birthday": .string("someday")]) { Issue.record("a bad birthday was taken") }
    if case .success = details(["urls": .array([.string("not a link")])]) { Issue.record("a bad link was taken") }
    guard case .success(let good) = details(["jobTitle": .string("Director of Design"), "urls": .array([.string("avery.example.com")])])
    else { Issue.record("refused"); return }
    #expect(good.jobTitle == "Director of Design")
    #expect(good.urls == ["https://avery.example.com"])
    if case .success(let change) = details(["birthday": .string(""), "nickname": .string("")], update: true) {
        #expect(change.removeBirthday && change.nickname == "")
    }
}

@Test func aChangesConfirmationComparesTheCardsWithoutLabels() {
    let args = ToolArgumentValues(values: ["currentGivenName": .string("Quinn"), "addPhoneNumbers": .array([.string("mobile: 415-555-0166")]),
                                         "newEmails": .array([.string("work: q@acme.example")])])
    let change = ContactEdits.Change(args, groups: allGroups)
    #expect(change.base.addPhoneNumbers == ["415-555-0166"])
    #expect(change.base.newEmails == ["q@acme.example"])
    #expect(change.labeled.addPhoneNumbers == ["mobile: 415-555-0166"])
    // Removing by replacement is still destructive, judged on the values without labels.
    let card = ContactsAccess.ContactSummary(identifier: "1", name: "Quinn Rivera", givenName: "Quinn", familyName: "Rivera", organization: nil,
                                             phoneNumbers: ["415-555-0166"], emails: ["q@acme.example", "quinn@home.example"])
    #expect(UpdateContactTool.impact(of: change.base, on: [card])?.impact == .destructive)
    #expect(ContactEdits.Change(ToolArgumentValues(values: [:]), groups: []).error?.contains("currentGivenName") == true)
}

@Test func aContactListingShowsLabelsAndDetails() {
    var card = ContactsAccess.ContactSummary(identifier: "1", name: "Jamie Park", givenName: "Jamie", familyName: "Park", organization: "Acme",
                                             phoneNumbers: ["415-555-0199"], emails: ["jamie@acme.example"])
    card.phoneLabels = ["mobile"]
    card.emailLabels = ["work"]
    card.jobTitle = "Product Manager"
    card.birthday = "--03-03"
    #expect(formatContact(card) == "Jamie Park [given: Jamie, family: Park] (Acme) — 415-555-0199 (mobile) — jamie@acme.example (work) [job title Product Manager; birthday --03-03]")
}

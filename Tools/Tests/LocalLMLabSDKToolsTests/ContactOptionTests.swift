import Contacts
import Foundation
import FoundationModels
import Testing
import LocalLMLabSDKCore
@testable import LocalLMLabSDKTools

// A developer's option on Contacts: pronouns, kept as a labeled social profile. An option that reads or
// writes a contact field declares its key, which joins every fetch.

private let pronouns = ContactOption(
    id: "acme.pronouns",
    tools: [.add, .update],
    arguments: [.choice("pronouns", "The person's pronouns, if the user says them.", ["she/her", "he/him", "they/them"])],
    triggers: [#"(?i)\bpronouns?\b"#, #"(?i)\b(she/her|he/him|they/them)\b"#],
    keys: [CNContactSocialProfilesKey],
    apply: { values, contact in
        guard let value = values.string("pronouns") else { return }
        contact.socialProfiles = contact.socialProfiles.filter { $0.label != "pronouns" }
            + [CNLabeledValue(label: "pronouns", value: CNSocialProfile(urlString: nil, username: value, userIdentifier: nil, service: "pronouns"))]
    },
    describe: { contact in
        contact.socialProfiles.first { $0.label == "pronouns" }.map { "pronouns \($0.value.username)" }
    })

private func arguments(_ tool: any Tool) throws -> Set<String> {
    let data = try JSONEncoder().encode(tool.parameters)
    let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    return Set(((object?["properties"] as? [String: Any]) ?? [:]).keys)
}

@Test func aContactOptionAddsItsArgumentAndKeys() throws {
    let plugin = SystemTools.contacts(options: .standard.adding(pronouns))
    #expect(plugin.optionGroups.first { $0.id == "acme.pronouns" }?.isPicked(by: "Add Sam Lee, she/her") == true)
    let tools = Dictionary(uniqueKeysWithValues: plugin.makeTools(groups: ["acme.pronouns"]).map { ($0.name, $0) })
    #expect(try arguments(tools["addContact"]!).contains("pronouns"))
    #expect(try arguments(tools["updateContact"]!).contains("pronouns"))
    #expect(tools["updateContact"] is CallImpactRatedTool)  // the change keeps its confirmation
    // Its key joins every fetch, and stays even when a plug-in is made later without options.
    _ = SystemTools.contacts()
    #expect(ContactOptionRegistry.keys.contains(CNContactSocialProfilesKey))
}

@Test func contactOptionsAreClashChecked() {
    let clash = ContactOption(id: "acme.title", tools: [.update], arguments: [.string("jobTitle", "Title.")], triggers: ["x"])
    #expect(SystemTools.validate(contacts: .standard.adding(clash)).first?.argument == "jobTitle")
    #expect(SystemTools.validate(contacts: .standard.removing(.work).adding(clash)).isEmpty)
    #expect(SystemTools.validate(contacts: .standard.adding(pronouns)).isEmpty)
}

@Test func aContactOptionSetsItsValueBeforeTheSave() {
    let contact = CNMutableContact()
    let apply = ContactEdits.applying([pronouns], ToolArgumentValues(values: ["pronouns": .string("they/them")]))
    #expect(apply?(contact) == nil)
    #expect(pronouns.describe?(contact) == "pronouns they/them")
    #expect(ContactEdits.applying([], ToolArgumentValues(values: [:])) == nil)
}

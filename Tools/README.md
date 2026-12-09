# LocalLMLabSDKTools

The Mac's own apps as tools for a local or private model: **Calendar, Reminders, Contacts, Weather, Clock and
Location**. Open source (Apache 2.0), built on `LocalLMLabSDKCore`'s public API only, like
`LocalLMLabSDKComponents`. Read it, fork it, change it.

Calendar, Reminders and Contacts cover most of what Apple's frameworks offer: places, all-day events, alerts,
repeats, other calendars and lists, priority, notes, links, time zones, labels, job titles, birthdays. A small model
still works with them, because those options come in **option groups** that reach the model only when a
conversation needs them ("every Tuesday" adds Repeat; "at Zuni Café" adds Place).

## Use it

```swift
import LocalLMLabSDKCore
import LocalLMLabSDKTools

// A chat's standard plug-ins, with these six in place of Core's 3.0 ones.
for plugin in SystemTools.standard(files: chatFolder, workspaces: [], defaultWorkspace: nil,
                                   filesPlugin: false, readsImages: true) {
    lab.tools.add(plugin, enabled: true)
}

// Or one at a time.
lab.tools.add(SystemTools.calendar(), enabled: true)
lab.tools.add(SystemTools.reminders(), enabled: true)
```

Use one copy of each plug-in: these, or Core's 3.0 ones, not both. They share plug-in ids and tool names
(`locallmlab.calendar`, `addCalendarEvent`), so saved chats and permissions carry over when an app switches, and a
second plug-in with the same id replaces the first.

## What stays in Core

Safety is the SDK's, not this package's, so a fork can't loosen it:

- **Permissions:** asking for Calendar, Reminders, Contacts or Location access, and the shared stores, are
  `SystemPermissions`'. These tools read and write through `SystemPermissions.calendarStore` and the others, and never
  ask.
- **Approvals:** impact ratings, the confirmation a user sees, and what the user approved. A tool that changes items
  it finds by name says which (`TargetResolvingTool`); Core resolves them when it asks the user, checks again just
  before the call runs, and refuses the call if they changed. Apple's identifiers stay inside the SDK; the model never
  sees them.
- **Picking:** which plug-ins and which option groups a turn gets, and keeping groups when a chat is reopened.

What this package owns is what a tool does with EventKit, Contacts, Core Location and Open-Meteo: finding, adding,
changing and deleting, the option groups' fields, the wording the model reads, and the words a chat shows for each
call (`ToolStatusTextProviding`).

## What each option group costs

Tokens each group adds when it's offered, on top of the plug-in's tools with no group (Qwen3.8 tokenizer / Apple's
on-device count, measured 2026-11-07 with `tool-matcher-eval --tool-tokens`). An app that never needs a group saves
that much every time the plug-in is offered.

| Plug-in | No group | Groups |
|---|---|---|
| Calendar | 1,281 / 1,146 | place 70 · all-day 169 · calendar 96 · alerts 113 · **repeat 429** · details 100 · time zone 98 |
| Reminders | 1,208 / 1,081 | list 102 · priority 76 · alerts 119 · **repeat 314** · details 94 |
| Contacts | 1,934 / 1,712 | labels 198 · work 124 · personal 256 · links 82 |
| Weather | 136 / 111 | hourly 81 |

## What isn't covered

Said plainly in the tools' own descriptions, so a model tells the user instead of doing part of a request:

- **Not possible through Apple's frameworks:** inviting attendees to an event; tags, subtasks, flags and sections in
  Reminders; contact notes (they need an entitlement Apple grants on request).
- **Not in this package yet:** alerts by place ("remind me when I get home"), contact groups and photos.

## Add your own option

An option adds a field to Calendar's, Reminders' or Contacts' add and change tools, without forking. Like ours, it
reaches the model only when a message matches its words, and it's kept for the rest of the conversation.

```swift
let videoLink = CalendarOption(
    id: "acme.videoLink",
    tools: [.add, .update],
    arguments: [.string("videoLink", "A video call link, e.g. \"https://meet.example.com/abc\".")],
    triggers: [#"(?i)\b(zoom|meet link|video (call|link))\b"#],
    covers: [.details],                       // our "It can't set notes or a link" goes while it's in
    apply: { values, event in                 // after ours, before the save
        switch values.change("videoLink") {
        case .keep: break
        case .remove: event.url = nil
        case .set(let link):
            guard let url = URL(string: link), url.scheme != nil else {
                throw OptionError("videoLink must be a full link.")   // nothing is saved; the model reads this
            }
            event.url = url
        }
    },
    describe: { event in event.url.map { "video call \($0.absoluteString)" } })   // shown in listings

lab.tools.add(SystemTools.calendar(options: .standard.removing(.details).adding(videoLink)), enabled: true)
```

- `ReminderOption` and `ContactOption` work the same way. A `ContactOption` lists the contact keys it reads or writes
  (`keys: [CNContactSocialProfilesKey]`): they join every fetch, since the Contacts framework raises an exception for a
  field that wasn't fetched.
- On a change, `values.change(name)` is `.keep`, `.remove` or `.set(value)`; the SDK tells the model how to remove a
  value ("an empty string removes it"), so the two agree.
- An argument name that's already ours, or another option's, stops a debug build with an assertion naming both; a
  release build leaves the option out and logs it. Put `#expect(SystemTools.validate(calendar: options).isEmpty)` in a
  test, so an update of this package that adds a name you use fails your tests, not a user's chat.
- An option can raise a call's rating (`impact: .destructive`); confirmations and permissions stay Core's.

## Changing it

- **Keep the ids and tool names.** Saved chats call tools by name; renaming one breaks the chats that used it.
- **Wording was tuned against real model failures.** Each change was checked against request sets on Qwen3.8 and
  Apple's on-device model (`examples/tool-matcher-eval`: `--calendar-calls`, `--reminder-calls`, `--contact-calls`).
  Run them after a change.
- **To add an action** (a "find free time" tool, say), fork the package: adding actions without forking isn't in 3.1.

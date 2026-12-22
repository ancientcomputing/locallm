# Tool Options

A small chat app that extends the SDK's built-in Calendar, Reminders and Contacts tools **without forking them**,
using the open tools package (`LocalLMLabSDKTools`). Built on public API only, as your app would be.

| File | What it shows |
|---|---|
| [`Options.swift`](Sources/ToolOptions/Options.swift) | Three options, one per app: a **video-call link** on events (replacing the built-in Details group), a **project code** on reminders (kept in the notes as `Project: PX-12`), and **work contacts** (numbers and emails saved under "work"). Copy one to start your own. |
| [`FreeTimePlugin.swift`](Sources/ToolOptions/FreeTimePlugin.swift) | A new action, **find free time**, as a plug-in of the app's own, reading through the SDK's shared calendar store. Adding an action to the built-in Calendar itself isn't in 3.1; for that, fork the tools package. |
| [`App.swift`](Sources/ToolOptions/App.swift) | The chat: the SDK's tool picker, every change approved by the user first, and access asked for through `SystemPermissions` when a turn needs it. |

## Run it

```bash
packaging/build.sh
```

```bash
open "dist/Tool Options.app"
```

It runs on Apple's on-device model, so there's nothing to download. To use a local open model instead, such as
Qwen3.8 27B:

```bash
open "dist/Tool Options.app" --args --model mlx:mlx-community/Qwen3.8-27B-4bit
```

Building MLX from source needs the Metal Toolchain (`xcodebuild -downloadComponent MetalToolchain`).

Try:

- "Add a video call with Chris on Thursday at 11, the link is https://meet.example.com/abc"
- "Take the video link off the call with Chris"
- "Remind me to file the PX-12 report on Friday"
- "Add my colleague Sam Lee, 415-555-0199"
- "When am I free tomorrow for an hour?"

The first time a message needs Calendar, Reminders or Contacts, macOS asks, and you choose
there; the message is then sent again, with the access or without it. Changes wait for your yes. The app writes to your real calendar, reminders and contacts.

For a quick check from the terminal, `--ask "message"` sends one message, prints what happened and quits; changes
are declined unless you add `--allow-changes`:

```bash
open -W --stdout /dev/stdout "dist/Tool Options.app" --args --ask "Remind me to file the PX-12 report on Friday"
```

## How an option works

```swift
let projectCode = ReminderOption(
    id: "example.project",
    tools: [.add, .update],
    arguments: [.string("project", "The project code the user gives, e.g. \"PX-12\".")],
    triggers: [#"\b[A-Z]{2,4}-\d+\b"#, #"(?i)\bproject\b"#],
    apply: { values, reminder in /* set it on the reminder before it's saved; throw OptionError to refuse */ },
    describe: { reminder in /* its part of a listed reminder's line */ })

lab.tools.add(SystemTools.reminders(options: .standard.adding(projectCode)), enabled: true)
```

- The argument reaches the model only once a message matches the option's words ("PX-12", "project"), and stays for
  the rest of the chat, like the SDK's own option groups.
- On a change, `values.change("project")` says whether to keep, remove or set the value; the SDK tells the model how
  to remove one.
- An argument name that's already the SDK's stops a debug build with a message naming both. Check it in a test too:
  `#expect(SystemTools.validate(reminders: options).isEmpty)`.
- Approvals, the approval pin and permissions stay the SDK's: an option can't loosen them.

See [`Tools/README.md`](../../Tools/README.md) for what each built-in group costs in tokens and what stays in Core.

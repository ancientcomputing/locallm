# ChatDK Chat

The [Quickstart](../../docs/quickstart.md)'s chat, grown up. It's a small Mac chat app built from the SDK's chat features
(the LocalLM Chat Development Kit, or ChatDK): saved chats, a model that runs on your Mac, and tools that ask before they change your files.

| File | What it does |
|---|---|
| [`Chats.swift`](Sources/ChatDKChat/Chats.swift) | The model, the saved chats, how each chat behaves, its tools, and a safe quit |
| [`ChatsView.swift`](Sources/ChatDKChat/ChatsView.swift) | The window: chat list, conversation, message box, approval sheet and download button |
| [`App.swift`](Sources/ChatDKChat/App.swift) | The app and its quit handling |

## What it shows

- **Saved chats.** Each has its own folder, and reopens where it left off.
- **Long chats.** A long chat is summarized at the model's tested size, and the model can search what came before.
- **Tools.** The clock, documents and files. Apple's on-device model picks the ones each message needs.
- **Asking first.** Changes in a folder you add wait for your yes. So does sending out text the assistant has read.
- **Limits on thinking.** The model can think for up to 6,000 tokens before each answer or tool call.
- **A safe quit.** Quitting during a reply stops the model first.

## Run it

You need a Mac with Apple silicon and 24 GB of memory or more, macOS 27 with Apple Intelligence turned on, and Xcode 27.

```bash
swift run -c release ChatDKChat
```

The first time, the app offers to download the model, Ternary Bonsai 2.5 27B (about 8 GB). To use another model, change
`Chats.repo` in `Chats.swift`, and the name and size shown in `ChatsView.swift`.

Try:

- "What time is it in Tokyo?"
- "Write a packing list and save it as packing.md"
- "My notes are in the folder ~/Documents/Trip. What's in them?" The app asks you to choose the folder first.

Chats are saved in `~/Library/Application Support/ChatDKChat/Chats`. They aren't encrypted.

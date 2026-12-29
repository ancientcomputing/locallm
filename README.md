# LocalLM SDK

Add a chat assistant that can use tools to your own Mac app, with the model running on the Mac: Apple's
on-device model or an open-weight model, or a hosted model when you want one. No per-token bill for local models,
and no data leaving the machine unless you choose. The SDK is free. Release notes are in the [CHANGELOG](CHANGELOG.md),
and the project site is [thisbrain.ai/locallm](https://thisbrain.ai/locallm/).

**You need:** a Mac with Apple Silicon, Xcode 27 to build, and macOS 27 with Apple Intelligence turned on. Apple's on-device
model also runs on macOS 26; open-weight, hosted and Private Cloud Compute models need macOS 27. The first chat needs no
account or key.

> **A new name.** From 3.0 this is the **LocalLM SDK**; it was the LocalLM Lab SDK. LocalLM Lab is the Mac app built on it.
> Nothing in your code changes: the modules, products and release files keep their names (`LocalLMLabSDKCore`,
> `LocalLMLabSDKInference`, …), and so does the API (`LocalLMLab`, `lab.makeSession`).

> **Looking for the LocalLM Lab app** (a Mac app for trying models, tools, MCP servers and prompts before you build with
> them)? That is [a separate page](APP.md). This page is for developers.

## What it looks like

A chat that can use Apple's on-device model, an open-weight model on the Mac, or a hosted model, and give any of them tools. Choosing the
model is one line, and the rest of your code doesn't change. Add this repo as a Swift package (in an Xcode project: File → Add Package
Dependencies, branch `3.2.0-GA`; or as a dependency in a `Package.swift`; [the quickstart](docs/quickstart.md) has the steps), then:

```swift
import LocalLMLabSDKCore
import LocalLMLabSDKInference   // open-weight models on this Mac (MLX)

extension RouteName { static let chat: RouteName = "chat" }   // a route is a name for "the model for this job"

let lab = LocalLMLab(configuration: .init(providers: [SystemModelProvider(), MLXModelProvider()]))

lab.models.route(.chat, to: .system)                                                          // Apple's on-device model
// lab.models.route(.chat, to: ModelID(scheme: "mlx", rest: "mlx-community/Qwen3-4B-4bit")!)  // an open-weight model on this Mac (download it first)
// lab.models.route(.chat, to: ModelID(scheme: "openai", rest: "gpt-…")!)                     // a hosted model (add a provider with your key)

let session = try lab.makeSession(route: .chat, tools: [ClockTool(), WeatherTool()])
for try await _ in session.streamResponse(to: "Do I need a jacket in Cupertino right now?") {}
// session.hostTranscript is @Observable: your SwiftUI view reads it and redraws as the reply streams.
```

![A chat window with a model picker set to Qwen3 4B running on the Mac. The model called a weather tool, shown as a row with a check mark, and answered from its result.](https://raw.githubusercontent.com/ancientcomputing/locallm/3.2.0-GA/docs/images/model-chat.png)

*The same question on Qwen3 4B, running on this Mac; the picker also offers Apple's on-device model. The tool row is the weather tool the model called. This window is [`examples/model-chat`](examples/model-chat/): about 200 lines. To build your own, start with [the quickstart](docs/quickstart.md); to run a finished version first, run this one.*

The model never runs code: it writes a tool call, your app runs the tool, and the result goes back. Tools that only read, like these two, run
as they are; a tool that changes data needs you to say who approves it ([the tool authorizer](docs/tool-authorizer.md)). The full chat, with
tool-call rows, servers and saved conversations, is [`examples/mcp-chat`](examples/mcp-chat/); switching between hosted models from one chat window is
[`examples/model-switch`](examples/model-switch/). Open-weight models: [the MLX guide](docs/local-models-mlx.md). Hosted: [online providers](docs/remote-providers.md).

## Where each model runs

Pick the model that you want to use. You can switch to a different model with one line, and an app can use more than one model.

| Model | Where it runs | Does data leave the Mac? | macOS | What you need |
|---|---|---|---|---|
| Apple's on-device model | On the Mac | No | 26 or later | Apple Intelligence turned on. Nothing to download, no key. |
| Open-weight models (MLX), such as Qwen, Gemma or Llama | On the Mac | No | 27 | A one-time download per model (about 2 GB for Qwen3 4B). See [the tested models](https://thisbrain.ai/locallm/mlx-models.html). |
| Private Cloud Compute | Apple's servers | Yes, to Apple's Private Cloud Compute | 27 | Apple's managed PCC entitlement for your app ([details](docs/sdk-guide.md#shipping-the-model-layer-through-app-store-connect)). |
| Hosted models (Claude, GPT, OpenRouter, any OpenAI-compatible server) | The provider's servers | Yes, to that provider | 27 | An API key from the provider. |

Whichever you choose, every tool call goes through the same gate, and your app decides what may run and what has to ask the
user first ([the tool authorizer](docs/tool-authorizer.md)).

## Start here

1. **[Quickstart](docs/quickstart.md)**: a working SwiftUI chat in about 50 lines, on Apple's on-device model, with nothing to
   download and no key. Needs macOS 27 with Apple Intelligence on, and Xcode 27 to build. Want to run a finished version first?
   [`examples/model-chat`](examples/model-chat/) is the same idea, complete.
2. **[Examples](examples/README.md)**: complete apps, from a command-line tool to a full chat with servers and
   tool-call rows. `examples/mcp-chat` is the one to read for a chat UI,
   and [answersearch-oss](https://github.com/ancientcomputing/answersearch-oss) shows hosted web search in a menu-bar app.
3. **[The SDK guide](docs/sdk-guide.md)**: the full reference.

## What is in the SDK

| Framework | What it gives you | Form |
|---|---|---|
| `LocalLMLabSDKCore` | The model layer (routes, sessions, Apple's on-device model), tools, an MCP client, the security runtime, connectors | Binary |
| `LocalLMLabSDKInference` | Open-weight models on the Mac through MLX, with a prompt cache | Binary |
| `LocalLMLabSDKRemote` | Hosted models: GPT, Claude's online API, OpenRouter, any OpenAI-compatible server | Binary |
| `LocalLMLabSDKClaude` | Claude through Apple's Foundation Models interface | Binary |
| `LocalLMLabSDKComponents` | Prebuilt SwiftUI: chat views, server and model settings | Source in [Components/](Components/) |
| `LocalLMLabSDKMCPAppsHost` | A server's own interactive views shown in a chat | Source in [MCPAppsHost/](MCPAppsHost/) |
| `LocalLMLabSDKTools` | The Calendar, Reminders, Contacts, Weather, Clock and Location tools, ready to extend | Source in [Tools/](Tools/) |

MLX models, hosted models and Private Cloud Compute need macOS 27; Apple's on-device model runs on macOS 26. The
SDK is proven under App Sandbox, with a signed path to both Developer ID distribution and the Mac App Store.
[LocalLM Lab](APP.md) itself runs on it.

## New in 3.2

Code that builds against 3.1 builds unchanged, but four things behave differently: attached pictures
go to more models, OpenRouter models get them only when you say so, local models use their maker's sampling settings, and
the assistant asks before it deletes a file the user didn't mention.

- **Pictures go to any model that sees them:** local vision models, Claude, and OpenAI's and Anthropic's models, not only
  Apple's. With a hosted model the picture leaves the Mac; `ChatSetup.images = .readText` keeps it here.
- **The prompt cache holds pictures,** so a chat with one stays fast on a local model.
- **More local models:** Muse Glimmer, Mistral 5 Nano, Dory 2.0, Spark X2.6 and Qwen3.8-Flash-Next, and pictures on Qwen4 and
  Nemotron 3.5 Super. Downloads are faster, and one that stops picks up where it was.
- **A long chat can search its earlier turns** after it has been compacted (off by default).
- **Safer file deletes:** hidden instructions in a page can no longer send a file the user never mentioned to the Trash without
  a question. If your app runs with nobody to answer, those deletes are refused. Edits and new files in a read-write folder
  still don't ask, so use "ask before changes" for folders that matter.
- **Fewer good replies cut off:** 3.1 could stop an answer that spelled a word out, or one in Hindi or Korean, as broken text.

See [What is new in 3.2](docs/sdk-guide.md#what-is-new-in-32), and the [CHANGELOG](CHANGELOG.md) for the known issues.

## New in 3.1

3.1 adds to 3.0 and removes nothing: code that builds against 3.0.0 builds unchanged.

- **Newer open-weight models** on the Mac, with the prompt cache on for them: Gemma 4, Qwen4 35B-A3B, Inkling 2 Mini
  and Ternary Bonsai 2.5. See [What is new in 3.1](docs/sdk-guide.md#what-is-new-in-31).
- **A reply that stalls, loops or falls apart is stopped**, and the app is told why (`GenerationStop`).
- **Changes to an MCP server's resources are reviewed like changes to its tools.** See
  [the security guide](docs/security-guide-for-hosts.md#4-servers-trust-approval-and-drift).
- **More MCP:** custom HTTP headers for a server, and `MCPClient` for talking to one server without a manager.
- **The open tools package, `LocalLMLabSDKTools`:** the Calendar, Reminders, Contacts, Weather, Clock and Location
  tools as source you can extend. See [Tools/README.md](Tools/README.md).

The [CHANGELOG](CHANGELOG.md) lists every addition.

## New in 3.0

- **A chat that stays fast with many tools.** Tools are *available*, not *attached*: a small picker chooses the few
  each message needs, and a server is contacted only when one of its tools is used. See
  [MCP in your app](https://thisbrain.ai/locallm/mcp-sdk.html#context).
- **A prompt cache for local models**, on by default, so follow-ups and tool loops don't re-read the whole
  conversation. See [the prompt cache](https://thisbrain.ai/locallm/prompt-cache.html).
- **Every tool call passes an authorizer.** The authorizer is the code that decides whether a call may run. A session
  built without one now refuses anything that could change data; in 2.3 it ran every call unasked. See
  [the tool authorizer](docs/tool-authorizer.md) (it has the upgrade steps).
- **Safe by default with tools you didn't write.** Around the authorizer: a server that changes its tools is held for
  review, outside content is treated as data, programs run in a sandbox, and decisions go to an audit stream. Start with
  [the security overview](docs/security-overview.md), then [the guide for host apps](docs/security-guide-for-hosts.md).
- **Loading a model reads only the disk.** Downloading is a step your app takes.
- **More of MCP:** resources and prompts in chat, richer tool results, paste-a-setup.

Upgrading? 3.0 is a breaking release: read **[docs/migrating-to-3.0.md](docs/migrating-to-3.0.md)**. From 1.x, read
[migrating-to-2.0](docs/migrating-to-2.0.md) first.

## Build with an AI coding agent

The repo is set up for Claude Code, Codex and other coding agents ([setup and prompts on the site](https://thisbrain.ai/locallm/coding-agents.html)). [`AGENTS.md`](AGENTS.md) lists what an agent can't
guess (confirm names in `docs/api-surface.md`, give every session an `authorizer:`, loading never downloads), and the
[`locallm-swift-app`](skills/locallm-swift-app/) skill carries the rest.

- **Work inside a clone.** `git clone` this repo and start your agent in it. Claude Code picks the skill up from
  `.claude/skills/`; other agents read `AGENTS.md`, which points to the skill's files.
- **Work in your own project.** Copy `skills/locallm-swift-app` into `~/.claude/skills/` (Claude Code), and give the agent the
  docs: clone this repo beside your project and start with `claude --add-dir ../locallm`, or rely on the skill's fallback to
  the same files on the `3.2.0-GA` branch.

**Starting from nothing?** You need an Apple Silicon Mac with macOS 27 and Xcode 27 (see above); no project yet is fine. Ask for a Swift package
you can open in Xcode, and ask the agent to explain what it built:

> Use the locallm-swift-app skill. I have a Mac with Apple Silicon, macOS 27 and Xcode 27, but I have never built a Mac app.
> Create a new SwiftUI Mac app called Chatty, using LocalLM SDK 3.2.0-GA, with a chat window that talks to Apple's on-device
> model. Start from docs/quickstart.md in the repo. I don't use Xcode much, so make it a Swift package I can open in Xcode and
> run. Build it, then tell me exactly how to run it, and explain in plain language what each file does and where the SDK is used.

A prompt that works well says what the agent can't read from the SDK: the version, which models, how the app is
distributed, who approves tool calls, and how to check the result.

> Use the locallm-swift-app skill. In this Xcode project, add a SwiftUI chat on LocalLM SDK 3.2.0-GA using Apple's
> on-device model and the Calendar tool. It is a direct-download app with a window, so ask the user before any tool that
> changes data. Start from `examples/mcp-chat` for the chat window and `examples/plate-today-tools` for the Calendar tools, and confirm API names in `docs/api-surface.md`, not from memory. When you
> are done, run a turn that creates a calendar event and show me it was not denied.

> Use the locallm-swift-app skill. Add Qwen3-4B-4bit through MLX to this app. Loading must not download silently: check
> the size, ask the user, then download. Show a progress bar, and handle a model that is not on disk.

## Documentation

- [Quickstart](docs/quickstart.md) and [the glossary](docs/glossary.md) (every term, in plain words)
- [The SDK guide](docs/sdk-guide.md) and [annotated examples](docs/annotated-examples.md)
- [The tool authorizer](docs/tool-authorizer.md)
- Security: [overview](docs/security-overview.md), [guide for host apps](docs/security-guide-for-hosts.md),
  [assurance case](docs/security-model.md)
- [MCP diagnostics](docs/mcp-diagnostics.md) and [tested models](docs/tested-models.md)
- [API surface](docs/api-surface.md) (machine-generated) and [CHANGELOG](CHANGELOG.md)
- Decision models (Jev): [in your app](https://thisbrain.ai/locallm/jev.html). The tools for them, JevDK and
  jev-serve, are their own project: [ancientcomputing/jevdk](https://github.com/ancientcomputing/jevdk).
- An [Agent Skill](skills/locallm-swift-app/) for building SDK apps with Claude Code or Codex.
- Want to try models, tools, MCP servers and prompts before you write code? See [LocalLM Lab, the app](APP.md): the
  download, its panels, and the `localai-cli` toolkit.

## About this repo and support

`ancientcomputing/locallm` is the public home of the SDK's releases, documentation and examples. The SDK's source
is closed; Components, MCPAppsHost and Tools ship as source. The 3.2.0-GA release is on the
[3.2.0-GA branch](https://github.com/ancientcomputing/locallm/tree/3.2.0-GA).

The SDK is free. ThisBrainAI also offers support agreements for teams that build on it, including security review
questions: see [thisbrain.ai/locallm](https://thisbrain.ai/locallm/). To suggest a feature, raise an issue.

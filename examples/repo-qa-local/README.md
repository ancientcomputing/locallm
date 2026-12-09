# Repo Q&A (local model)

**Repo Q&A (local model)** is the same command-line tool as [`repo-qa`](../repo-qa) — give it a
GitHub repo and a question, get an answer from that repo's documentation via
[Deepwiki](https://deepwiki.com)'s MCP server. The one change: instead of Apple's built-in model,
the answer comes from an **open-weight model you download and run on your own Mac**.

"Open-weight" means the model's weights are published — here, on Hugging Face — for anyone to
download. "Run locally" means it executes on your Mac's GPU through Apple's MLX framework, with
nothing sent to a server. The default is `mlx-community/Qwen3-8B-4bit`, about 4.5 GB, downloaded
once on first run.

The part of the SDK that makes this manageable is the **model layer**: you name a model, and it
checks the model fits in this Mac's memory, downloads it with a progress bar, loads and unloads
it as needed, and hands you a chat session — the *same* session API you'd use for Apple's model
or Claude. Moving from `repo-qa` to this version is a small change; the Deepwiki / MCP half
keeps repo-qa's shape, with the server added to the lab's manager (`lab.mcp`) instead of one of
its own.

**What it highlights for SDK developers:**

- **The smallest model-layer example.** Just the essential calls — check the model fits, download
  it, point a name at it, open a session. [`code-buddy`](../code-buddy) is the full version (two
  models, routing between them, streamed output, an agent loop).
- **The model layer is a swap-in, not a rewrite.** Diff this `main.swift` against `repo-qa`'s:
  the same server, the same tools; what changes is where the MCP manager lives (`lab.mcp`) and how
  the session is created ([table below](#what-the-model-layer-adds-diff-against-repo-qa)).
- **One MCP manager: `lab.mcp`.** An app that uses `LocalLMLab` adds its servers to `lab.mcp` and
  lets `makeSession` build the MCP tools; it never makes an `MCPServerManager` of its own. (repo-qa
  has no `LocalLMLab`, so its own manager is right there.)
- **Any MLX model, or fall back to Apple's.** `--model <hf-repo>` runs a different open-weight
  model; `--apple` uses Apple's on-device model instead — the same code path handles all of them.

> **Want the on-device-model version instead?** [`repo-qa`](../repo-qa) is this exact tool with
> `SystemLanguageModel.default` and no model layer. Diff the two `main.swift`s to see what the
> model layer adds.

## Quick start

Do **Getting the SDK & toolchain** below first (you need Xcode 27 and the Metal
Toolchain — one-time). Then, from this directory:

```bash
swift run RepoQALocal anthropics/claude-code "What is the plugin system?"
```

First run downloads the model (~4.5 GB for the default, `mlx-community/Qwen3-8B-4bit`); after that
it's local and offline.

## Getting the SDK & toolchain

Copy-paste each step. Step 1 is one-time machine setup; step 2 sets up your terminal session
(re-run it in every new terminal).

**1. Install Xcode 27.** Get it from the Mac App Store or
[developer.apple.com/xcode](https://developer.apple.com/xcode/).
`Package.swift` requires `platforms: [.macOS("27.0")]`, so an older Xcode fails with `'v27' is unavailable`.

**2. Point `swift` at Xcode 27** for the terminal you'll build from:

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

Skip it if `xcode-select -p` already points at Xcode 27 (adjust the path if yours lives elsewhere). Leaves your system default alone; lasts only for the current terminal. `Package.swift` builds
against SDK `3.1.0-RC` (its `defaultSDKVersion`) with no further setup — it links **two** binaries,
`LocalLMLabSDKCore.xcframework` and `LocalLMLabSDKInference.xcframework` (the MLX runtime), from
that one GitHub Release. `export LOCALLM_SDK_VERSION=<version>` to pin a different published
release. **No Metal Toolchain needed** — the prebuilt Inference xcframework bundles the compiled
`default.metallib`; you only need it if you build the SDK from source.

These last only for the current terminal — re-run step 2 in each new terminal (or add both
`export` lines to your `~/.zshrc`).

**3. Build:**

```bash
swift build
```

The first `swift build` downloads the two xcframeworks. The first `swift run` (below) also
downloads the model. `MLXModelProvider.validate` refuses a model whose weights exceed ~70% of
this Mac's RAM — see [`docs/tested-models.md`](../../docs/tested-models.md) for which open-weight
models tool-call reliably.

## Running it

Assumes the two `export`s from step 2 are set in this terminal.

```bash
swift run RepoQALocal anthropics/claude-code "What is the plugin system?"
swift run RepoQALocal facebook/react                 # no question → "what does this repo do?"
swift run RepoQALocal --model mlx-community/Qwen2.5-3B-Instruct-4bit apple/swift-nio "how does the event loop work?"
swift run RepoQALocal --apple anthropics/claude-code "What is the plugin system?"   # Apple's on-device model instead
```

## In Xcode

A command-line tool, so there's no `.xcodeproj` to ship (unlike the SwiftUI examples):
**File ▸ Open → `Package.swift`**, pick the **RepoQALocal** scheme, Run — in **Xcode 27 or newer** (macOS 27 target → an older Xcode fails with `'v27' is unavailable`). Output
goes to the Xcode console.

- **Set the arguments in the scheme**: **Product ▸ Scheme ▸ Edit Scheme… ▸ Run ▸ Arguments** —
  e.g. `--apple`, `anthropics/claude-code`, and the question as separate entries.
- No signing setup — a plain CLI tool signs ad-hoc automatically; the MLX model download needs
  no entitlement outside a sandbox.
- `RepoQALocal` takes a GitHub `owner/repo` slug (not a path), so Xcode's working directory
  doesn't matter.

## Output — answer on stdout, everything else on stderr

Run it in a terminal and you see everything; nothing to enable. The streams are split on purpose:

- **stdout** — *only* the model's final answer.
- **stderr** — `model: …`, download `%`, `Connecting to Deepwiki…`, the tool list, `Asking: …`,
  errors.

So you can keep just the answer (with a thinking model such as Qwen3, its reasoning comes first, in
a `<think>` block, since it is part of the reply):

```bash
swift run RepoQALocal facebook/react 2>/dev/null           # just the reply to the terminal
swift run RepoQALocal facebook/react > answer.md            # save the answer, watch progress live
swift run RepoQALocal facebook/react 2>&1 | tee run.log     # capture the whole run
```

(`2>/dev/null` = throw away stderr; `>` redirects stdout; `2>&1` merges stderr into stdout.)

## Where the model is stored

This is a CLI (not sandboxed), so the weights go to the standard Hugging Face cache:

```
~/.cache/huggingface/hub/models--mlx-community--Qwen3-8B-4bit/
    snapshots/<commit-sha>/     # config.json, *.safetensors, tokenizer…
    blobs/                       # the actual bytes (snapshot files symlink here)
```

- `du -sh ~/.cache/huggingface/hub/models--mlx-community--Qwen3-8B-4bit` — ~4.5 GB for the default.
- Shared with [`code-buddy`](../code-buddy) and any other unsandboxed tool on the same model layer
  — download once, reused everywhere. (A *sandboxed* app like [`workspace-buddy-local`](../workspace-buddy-local)
  gets its own copy inside its container instead.)
- `rm -rf` that directory to reclaim the space, or set `HF_HUB_CACHE` / pass
  `MLXModelProvider(cacheDirectory:)` to put it elsewhere.

## Which version of the model you get

The default model is pinned to the exact Hugging Face commit this example was tried against
(`shippedPins` in the source), so a fresh download never silently fetches whatever the repo's `main` has
become. A model you choose yourself with `--model` isn't known ahead of time, so it is pinned to the
version you first download, and a later re-download gets those same bytes. The run prints
`pinned to <commit> (shipped with this example | first download)`. First-download pins are saved
to `~/Library/Application Support/RepoQALocal/LocalLMLab/mlx-pins.json`, outside the model cache, so
they survive `rm -rf` on the cache; delete that file to forget them. To change a default, review the
new version, then update the repo and its commit together. See
[Pinning, updating and cleaning up model versions](../../docs/local-models-mlx.md#pinning-updating-and-cleaning-up-model-versions).

## What the model layer adds (diff against `repo-qa`)

The Deepwiki half of `main.swift` follows `repo-qa` — connecting, offering each tool from its
live schema, excluding `read_wiki_contents` (same reasons; see `repo-qa`'s README). The
differences:

| `repo-qa` | `repo-qa-local` |
|---|---|
| `import LocalLMLabSDKCore` | `+ import LocalLMLabSDKInference` |
| `SystemLanguageModel.default` availability check | `MLXModelProvider` + `LocalLMLab` + `lab.models.route(.local, to: …)` |
| — | `mlx.validate` → `mlx.download` (streamed) if the weights aren't local yet |
| `let manager = MCPServerManager()` → `manager.addServer(…)` | `lab.mcp.addServer(…)` — the lab's manager; never a second one |
| an `MCPTool(descriptor:manager:)` per tool | `lab.mcp.setToolEnabled(true, server:tool:)` per tool — a new server's tools start **disabled** (security default), so without this the model gets no tools |
| `LanguageModelSession(tools: tools) { instructions }` | `lab.makeSession(route: .local, instructions:, includeMCPTools: true)` — builds the `MCPTool`s from `lab.mcp`'s enabled tools |
| `session.respond(to:)` (a `LanguageModelSession`) | `session.respond(to:)` (a `LocalLMLabSession`) — same FoundationModels session underneath, plus the SDK's context-overflow retry and per-turn MCP tool refresh |

That's the point: the model layer is a swap-in, not a rewrite.

> **Building a UI for this?** This CLI prints download `%` to stderr by hand to show the raw
> `mlx.download` event stream. A real app doesn't need to: `Components`' `ModelPickerView`
> ([`docs/sdk-guide.md`, "Components"](../../docs/sdk-guide.md#components-prebuilt-swiftui-mcp-servers--the-model-layer))
> binds to `lab.models` and renders the model list, availability badges, on-disk sizes, the
> progress bar, and an "Add from Hugging Face" field for you.

## Verified live

```
model: mlx:mlx-community/Qwen3-8B-4bit  ·  SDK 3.1.0-RC
pinned to 545dc42 (shipped with this example)
Connecting to Deepwiki…
Skipping read_wiki_contents: excluded by this example.
Enabled 2 tool(s) from Deepwiki's live schema: ask_wiki_question, read_wiki_structure

Asking: Regarding the GitHub repository "facebook/react": What does this repo do?

<think>… The tool's response provided a detailed breakdown of the repository's components and purpose … </think>

The **facebook/react** repository is the **monorepo for React**, a JavaScript library for
building user interfaces. [...]
```

A real, unmocked run — Qwen3-8B-4bit called Deepwiki's `ask_wiki_question` and answered from the
repo's actual docs. (The `<think>…</think>` block is the model's own reasoning; the 1.0-beta MLX
bridge streams it through inline — carve it out consumer-side if you want a clean answer.) The
`--apple` path was confirmed the same way against the on-device model.

## More

- [`repo-qa`](../repo-qa) — the on-device-model original this is a twin of.
- [`code-buddy`](../code-buddy) — the model layer end to end.
- [`docs/sdk-guide.md`, "The model layer"](../../docs/sdk-guide.md#the-model-layer-models-routing-and-sessions) —
  the model layer, in prose.
- [`docs/tested-models.md`](../../docs/tested-models.md) — which open-weight models tool-call.

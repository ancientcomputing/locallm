# Plate Today

**The idea.** Your plans for the day live in several apps at once — some meetings in Calendar, a
few things in Reminders, more tasks in an online to-do list. A local AI model can look at all of
them and write you one short summary, so you don't have to check each app and combine the answers
in your head. And because the model runs on your Mac, none of that personal data is sent anywhere.

**Plate Today** is a small SwiftUI app that does this for one question: *what's on my plate
today?* It reads today's events from **Calendar**, open items from **Reminders**, and tasks from
**Todoist** (via Todoist's MCP server), then asks Apple's on-device model to write the summary.
"Done" clears everything, including the Todoist sign-in — it's a demo, not something that should
keep access to your accounts after you close it.

**What it illustrates for SDK developers.** A native app that links `LocalLMLabSDKCore` directly
and feeds three real data sources into one model call — two Apple connectors (Calendar,
Reminders) and one MCP server with a real OAuth flow (Todoist). Nothing is mocked: real TCC
permission prompts, a real browser OAuth round trip, real on-device inference. This is the
**"Path B"** version, where you hand-write one `Tool` adapter per source;
[`plate-today-tools`](../plate-today-tools/) is the identical app rebuilt on the SDK's ready-made
Tools ("Path A") — diff the two to see what changes. The blow-by-blow of where each permission
prompt and the OAuth flow fire is in
[`docs/walkthrough-plate-today.md`, "The reference-app walkthrough"](../../docs/walkthrough-plate-today.md).

## What you'll see

Running a signed build (`packaging/build-and-sign.sh`, below — the plain `swift run` can't get
real Calendar/Reminders/OAuth access):

1. **Launch.** macOS asks for **Calendar** then **Reminders** access — allow both.
2. **A browser window opens** for Todoist sign-in and consent (the first time, and again after
   you press Done). When you've approved it, the browser says "Done" and Plate Today comes back to the front.
   The reply goes to `http://127.0.0.1` on your own Mac, not to a `platetoday://` link, because
   [Edge and Chrome can warn about app links](../../docs/mcp-guide.md#edge-and-chrome-can-warn-when-sign-in-returns-to-your-app).
   The code is in [`SignInReplyListener.swift`](Sources/PlateToday/SignInReplyListener.swift), ready to copy.
3. **The model works for a few seconds**, then a plain-language paragraph appears: today's
   meetings, what's due, what's overdue — drawn from all three sources at once, not one at a time.
4. **Done** signs out of Todoist and quits.

Runs on macOS 26 or later on Apple silicon with Apple Intelligence enabled (Xcode 27 to build).

## Getting the SDK

This branch tracks `3.2.0-GA` and runs on macOS 26 or later. Build with **Xcode 27**
(`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`) — an older Xcode can't build it. Nothing to download or unzip by hand — `Package.swift` resolves
`LocalLMLabSDKCore` as a binary dependency, building against `3.2.0-GA` by default:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift build
```

Set `LOCALLM_SDK_VERSION` to build against a different published release — from a shell, not
inside Xcode (its package resolution doesn't see shell environment variables). See
[`../README.md`](../README.md#building--running-an-sdk-example) for the CLI / Xcode workflows and
how to change the SDK version.

## Open in Xcode and Run

A committed `PlateToday.xcodeproj` is the lowest-friction way to try the full app. **Open it in
Xcode 27 or newer**. Launch Xcode and **File ▸ Open**, or:

```bash
open -a Xcode PlateToday.xcodeproj
```

Pick the **PlateToday** scheme and Run. It builds a real `.app` — menu bar, Dock icon,
`platetoday:` OAuth redirect scheme, the Calendar/Reminders entitlement and usage strings — with
**Todoist on, Contacts and Location/Weather off** (the default feature set).

**Signing.** The project is set to **Automatic** with no hard-coded team, so Xcode signs the Run
build with your **Apple Development** identity — which is what makes the Calendar/Reminders
prompts dependable (they're unreliable under an ad-hoc signature).

| Your Xcode setup | What happens on Run |
|---|---|
| One Apple ID in **Xcode ▸ Settings ▸ Accounts** (a **free** one is enough) | Xcode picks it automatically — real `Apple Development` signing, prompts work |
| No Apple ID | Run stops with *"Signing … requires a development team"* — add a free Apple ID, **or** open the **PlateToday** target ▸ **Signing & Capabilities** and choose **Sign to Run Locally** (ad-hoc; app still runs, but Calendar/Reminders prompts may misbehave) |

This only affects the Xcode Run build. `packaging/build-and-sign.sh` ignores the project file and
signs with whatever `APP_IDENTITY` you pass it (ad-hoc if unset) — see the
[signing table in `../README.md`](../README.md#signing-a-app--app_identity).

Generated from [`project.yml`](project.yml) with
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen && xcodegen generate`)
— edit `project.yml`, not the `.xcodeproj`. Turn on Contacts/Location by adding the flag to
`SWIFT_ACTIVE_COMPILATION_CONDITIONS` there (plus the matching usage string + entitlement). To
pin a different SDK release for the Xcode build, edit `defaultSDKVersion` in `Package.swift`
(Xcode ignores `LOCALLM_SDK_VERSION`).

## Quick dev-loop run (no signing, no TCC)

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
swift run
```

Fast, but **cannot** get real Calendar/Reminders access (no code signing means TCC denies bare CLI
binaries outright). Useful for compiler-level iteration only. `TODOIST_MCP_URL` overrides the default `https://ai.todoist.net/mcp`
if you need to point at a different server for testing.

## Distributable build: `packaging/build-and-sign.sh`

For just trying the app, the Xcode project above is enough — it already produces a locally-signed
`.app` that exercises the Calendar/Reminders TCC prompts and the Todoist OAuth flow. Use this
script when you want a build you can hand to another Mac: Developer-ID signed and notarizable,
with the entitlements and Info.plist keys applied by the script rather than by `project.yml`. A
**free "Apple Development"** identity still produces a valid local build (an ad-hoc one won't
hold the permission grants); a Developer ID is what makes it distributable. See the
[signing table in `../README.md`](../README.md#signing-a-app--app_identity).

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
APP_IDENTITY="Apple Development: Your Name (TEAMID)" \
NOTARIZE_APP=0 \
./packaging/build-and-sign.sh
```

### Environment variables

| Variable | Required | Default | Purpose |
|---|---|---|---|
| `LOCALLM_SDK_VERSION` | No | `3.2.0-GA` | Read by `Package.swift` (not the script) — set it to build against a different published release. |
| `APP_IDENTITY` | No | ad hoc | A codesigning identity — a **free** "Apple Development" one works. See the [signing table](../README.md#signing-a-app--app_identity). `SIGN_IDENTITY` also works as a fallback name. |
| `VERSION` | No | `0.1.0` | Stamped into `CFBundleShortVersionString`/`CFBundleVersion`. |
| `NOTARIZE_APP` | No | `1` | Set to `0` to skip Apple notarization for fast local sign-and-test iteration. **The output isn't Gatekeeper-approved without notarization** (`spctl` rejects it) — fine for direct-launch testing, not for distribution. |
| `KEYCHAIN_PROFILE` | Only if `NOTARIZE_APP=1` | — | Created once via `xcrun notarytool store-credentials <profile-name>`. `NOTARY_PROFILE` also works as a fallback name. |
| `TEAM_ID` | No | — | Passed to `notarytool submit` if set; usually unneeded if your `KEYCHAIN_PROFILE` already implies one team. |
| `DEVELOPER_DIR` | Yes (on macOS 27) | `/Applications/Xcode.app/Contents/Developer` | Must point at Xcode 27; an older Xcode can't build it. |
| `PLATETODAY_INCLUDE_LOCATION_WEATHER` | No | `0` | Build-time opt-in for the Location + Weather tools. Off by default — Location Services can be flaky, and unlike Calendar/Reminders/Contacts, its TCC grant can't be cleanly reset with `tccutil reset Location <bundle-id>` (only `tccutil reset All` or a manual System Settings removal works). |
| `PLATETODAY_INCLUDE_CONTACTS` | No | `0` | Build-time opt-in for the Contacts connector (on-demand enrichment, not part of the default daily-summary flow — avoids an extra TCC prompt by default). |
| `PLATETODAY_APP_SANDBOX` | No | `0` | Build-time opt-in for an App Sandbox build (proof-of-concept for Mac App Store compatibility — see `docs/sdk-guide.md`, "App Sandbox" for what's confirmed working under sandbox). |

## Mac App Store build: `packaging/build-and-sign-mas.sh`

A parallel path — Apple Distribution signing + provisioning profile instead of Developer ID,
always-sandboxed, produces a signed `.pkg` via `productbuild` instead of a notarized `.dmg`. This
exact pipeline has been run for real: Transporter accepted the upload and the build cleared for
internal TestFlight testing.

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
VERSION=1.0.0 ./packaging/build-and-sign-mas.sh
```

`APP_SIGN_IDENTITY` (an "Apple Distribution" identity), `INSTALLER_SIGN_IDENTITY` (a "3rd Party
Mac Developer Installer"/"Mac Installer Distribution" identity — a genuinely different certificate
type from Apple Distribution), and `PROVISIONING_PROFILE` are all auto-discovered from your
keychain / `~/Library/Developer/Xcode/UserData/Provisioning Profiles/` if not set explicitly. See
`docs/sdk-guide.md`, "Mac App Store signing setup" for the one-time Apple Developer Portal setup this assumes (certificate,
App ID, provisioning profile). `PLATETODAY_INCLUDE_LOCATION_WEATHER`/`PLATETODAY_INCLUDE_CONTACTS`
work the same as above; `PLATETODAY_INCLUDE_TODOIST` (default `1`, included) is the build-time
opt-**out** if you want to build without a Todoist account.

## Trying the Contacts enrichment (opt-in)

By default plate-today checks Calendar, Reminders, and Todoist — a fixed set, all listed in the
prompt. The Contacts tool is different: it's registered but **not** in the prompt, so the model
only calls it *on its own* when a calendar event or reminder names a specific person and it
decides looking them up is useful (the tool's own description tells it when). This is the
example's point — a tool the model reaches for conditionally, with a permission it requests only
on first use, rather than up front.

**Build it in** — pass `PLATETODAY_INCLUDE_CONTACTS=1` to `build-and-sign.sh`; the script adds
the `NSContactsUsageDescription` string and the `com.apple.security.personal-information.addressbook`
entitlement for you:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
APP_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARIZE_APP=0 PLATETODAY_INCLUDE_CONTACTS=1 \
./packaging/build-and-sign.sh
```

**Set up a run that will actually trigger it:**

1. In **Contacts.app**, make sure there's a person you can recognize in a summary — add one if
   needed, with a name plus an email, phone, or organization (those are what the tool returns).
2. In **Calendar.app**, create an event **for today** whose title names that person —
   e.g. *"Coffee with Jane Smith"* — or add them as an invitee.
3. Launch the signed build. Grant **Calendar** and **Reminders** at launch as usual — still no
   Contacts prompt yet.
4. While the model is working, a **"Plate Today would like to access your contacts"** prompt
   appears — because the model chose to look Jane up. Allow it.
5. The summary comes back enriched: *"…your 10am coffee with Jane Smith (jane@acme.com)…"*
   instead of just *"coffee with Jane Smith."*

If nothing on today's calendar names someone in your Contacts, the model won't call the tool and
you'll see no Contacts prompt — that's the expected on-demand behavior, not a failure.

**Reset the grant between runs** with
`tccutil reset AddressBook lab.locallm.sdk.reference.platetoday`.

## Troubleshooting

- **"The information you're about to submit is not secure" after you approve Todoist** (Edge, Chrome): the app
  couldn't listen on `127.0.0.1`, so it used its `platetoday://` link, and its window says so. The usual reason is
  a sandboxed build without the `com.apple.security.network.server` entitlement; the packaging scripts add it. If
  the address bar starts with `platetoday://`, it's safe to click **Send anyway**. If you clicked **Go back**,
  approve again, or quit the app and start over. See
  [the MCP guide](../../docs/mcp-guide.md#edge-and-chrome-can-warn-when-sign-in-returns-to-your-app).
- Failure screen showing `FoundationModels.LanguageModelSession.GenerationError Code=-1 "(null)"`
  with an underlying `com.apple.tokengeneration` error (e.g. `Code=10`) — a generic on-device
  generation failure from FoundationModels itself, not a signing/TCC/OAuth problem (confirmed on a
  properly signed build via `build-and-sign.sh`, with Calendar/Reminders/Todoist access already
  granted). Confirmed transient: quitting and relaunching produced a normal summary on the very
  next attempt with no other change. The same generic `error -1` is also documented as transient
  in [`examples/localai-cli/README.md`](../localai-cli/README.md#troubleshooting)'s Troubleshooting
  section. If it persists across several retries, that's no longer this known transient case — as
  of SDK 0.7.1, the failure screen shows Core's `GenerationErrorDescription.describe(_:)` output
  instead of the raw error, so a retry that keeps failing will actually tell you which
  `GenerationError` case fired (guardrail violation, context window overflow, decoding failure,
  etc.) — see `docs/mcp-guide.md`, "The MCP client API"'s "On reading `GenerationError` failures" for the full list.

## More

- [`docs/sdk-guide.md`](../../docs/sdk-guide.md) — the full SDK guide, including entitlements,
  MCP auth types, Keychain storage, and the full API reference.
- [`docs/annotated-examples.md`](../../docs/annotated-examples.md) — this app's full source with
  every SDK touchpoint marked.

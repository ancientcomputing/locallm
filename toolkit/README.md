# LocalLM Lab — CLI Toolkit

The `localai-cli` toolkit lets 3rd-party apps and scripts call LocalLM Lab's
local AI helper directly — no HTTP server, just a subprocess call with JSON
on stdin/stdout. It's `localai-cli` plus its helper — `localai-playground-run`
on macOS 27, `localai-playground-run-compat` on macOS 26.

Full CLI reference: [thisbrain.ai/locallm/cli.html](https://thisbrain.ai/locallm/cli.html)

Usage examples: [../examples/localai-cli/](../examples/localai-cli/) (Python)
and [../examples/localai-cli-swift/](../examples/localai-cli-swift/) (Swift).

## Download

Starting with `1.0.0-GA`, the toolkit is shipped as
release assets on
**[github.com/ancientcomputing/locallm](https://github.com/ancientcomputing/locallm/releases)**,
alongside the LocalLM Lab app DMG and the SDK xcframeworks.
Latest (`3.2.0-GA`, on the `v3.2.0-GA` release):

```bash
curl -LO https://github.com/ancientcomputing/locallm/releases/download/v3.2.0-GA/localai-toolkit-3.2.0-GA-arm64.zip
curl -LO https://github.com/ancientcomputing/locallm/releases/download/v3.2.0-GA/localai-toolkit-3.2.0-GA-arm64.zip.sha256
```


## Verify

```bash
shasum -a 256 -c localai-toolkit-3.2.0-GA-arm64.zip.sha256
```

## Install

```bash
unzip localai-toolkit-3.2.0-GA-arm64.zip
```

This produces `localai-cli`, `localai-playground-run` (macOS 27),
`localai-playground-run-compat` (macOS 26), and a `runtime/` folder holding
the libraries and resources they load. Keep `runtime/` next to the
executables — the folder moves as a unit — and `localai-cli` picks the right
helper next to itself based on the OS. Call `localai-cli` by its full path: typed
as a bare name, it looks for its helper in the folder you're in and doesn't find it.

On macOS 26 only the Apple on-device model (`system`) is available; Claude, online
providers and open-weight (MLX) models need macOS 27. Private Cloud Compute works
inside the app, not from `localai-cli`.

`localai-cli` reads `~/Library/Application Support/LocalLM Lab/app-config.json`,
which LocalLM Lab writes from its **Connectors**, **MCP Servers**, and
**AI Models** screens. LocalLM Lab must be **running** for `localai-cli` calls
to work — connector and MCP calls execute inside the app's own process, reached
over a local socket. See the examples folders above for setup and sample calls.

Which tool calls run is set in LocalLM Lab's **Security** panel: **API Lab: tool access** applies to
`localai-cli` (both `--run` and `--chat`), since a script has no window to confirm a call in. At
**Reads only**, every MCP tool call is refused. See
[Which calls run](../examples/localai-cli/README.md#which-calls-run-locallm-labs-security-settings).
3.0.0-GA toolkit downloads from before November 16, 2026 ignore that setting; download it again.

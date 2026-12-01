# Candra

Candra is a Mac app that turns your Hex meeting transcripts into [Radical Candor](https://www.radicalcandor.com/) coaching.

It reads your transcripts, then asks your own AI CLI to find the moments that matter. For each one you get:

- a timestamped quote from the meeting
- its place on the Radical Candor 2x2 (care personally, challenge directly)
- a short pointer where one helps
- 2–3 tips drawn from the patterns across moments

The feedback is saved locally. Candra only reads the Hex folder; it never changes it.

## Requirements

- macOS 14+ on Apple silicon
- Hex, which makes the meeting transcripts
- One supported AI CLI, installed and signed in: `claude` (Claude Code), `opencode` or `pi`

## Install

The release build is ad-hoc signed (not notarised), so macOS asks for Documents-folder access again after each upgrade.

### With mise (recommended)

Add to `~/.config/mise/config.toml` (merge into your existing `[settings]` table if you have one):

```toml
[settings]
use_versions_host = false
minimum_release_age_excludes = ["github:tom-b001/candra"]

[tools."github:tom-b001/candra"]
version = "latest"
strip_components = 0
postinstall = 'rm -rf /Applications/Candra.app && ditto "$MISE_TOOL_INSTALL_PATH/Candra.app" /Applications/Candra.app'
```

- `use_versions_host = false`: mise asks `mise-versions.jdx.dev` before GitHub, and that returns 404 for this repo unless you set this or configure a `GITHUB_TOKEN`.
- `minimum_release_age_excludes`: lets mise see a brand-new Candra release immediately, without lowering the release-age guard for your other tools.

Then:

```sh
mise install                          # first install, into /Applications/Candra.app
mise outdated                         # check for a newer release
mise upgrade github:tom-b001/candra   # upgrade to the latest release
```

Installed before to `~/Applications`? Delete `~/Applications/Candra.app` and re-pin the new one to the Dock.

### With the GitHub CLI

Install or update with one command:

```sh
gh release download --repo tom-b001/candra --pattern Candra-macos-arm64.zip --dir "$TMPDIR" --clobber \
  && rm -rf /Applications/Candra.app \
  && ditto -x -k "$TMPDIR/Candra-macos-arm64.zip" /Applications
```

`gh` downloads don't set the quarantine flag, so the app opens normally. If you download the zip in a
browser instead, macOS quarantines it: move the app to `/Applications`, then either choose Open Anyway in
System Settings → Privacy & Security, or run
`xattr -dr com.apple.quarantine /Applications/Candra.app`.

## AI agent setup

Candra asks your own AI CLI for the coaching. Supported: `claude` (Claude Code), `opencode` and `pi`.
Candra looks for them in that order (`claude`, then `opencode`, then `pi`) on your `PATH`, including mise shims and the usual
install folders such as `~/.local/bin` and `/opt/homebrew/bin`, and uses the first one it finds. To use a different one, or a specific
path, set it in Candra's Settings.

## Building from source

Needs mise and Xcode. `make check` runs the tests and builds the app. `make install` builds a Release copy into `/Applications/Candra.app`.
See `AGENTS.md` for the other commands.

## Releasing

`make package` builds an ad-hoc signed arm64 `build/Candra-macos-arm64.zip`.
`make release VERSION=x.y.z` packages it and publishes it (from a clean, pushed commit) with `gh release create vx.y.z --generate-notes`.
(`make install` is separate: it keeps your Apple Development signing for local use.)

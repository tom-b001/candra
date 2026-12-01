# Candra

A macOS app that analyses Hex meeting transcripts. The MVP coaches you against the Radical Candor framework.

## Install

Candra needs macOS 14+ on Apple silicon. The release build is ad-hoc signed (not notarised), so macOS asks for Documents-folder access again after each upgrade.
While the repo is private, mise and `gh` need a GitHub token with access to it (`gh auth login`; for mise add
`[settings.github] credential_command = 'gh auth token --hostname "$MISE_CREDENTIAL_HOST"'`).

### With mise (recommended)

Add to `~/.config/mise/config.toml`:

```toml
[tools."github:tom-b001/candra"]
version = "latest"
strip_components = 0
postinstall = 'mkdir -p ~/Applications && rm -rf ~/Applications/Candra.app && ditto "$MISE_TOOL_INSTALL_PATH/Candra.app" ~/Applications/Candra.app'
```

Then `mise install` installs it to `~/Applications/Candra.app`.
To upgrade: `mise upgrade github:tom-b001/candra`.

### With the GitHub CLI

Install or update with one command:

```sh
gh release download --repo tom-b001/candra --pattern Candra-macos-arm64.zip --dir "$TMPDIR" --clobber \
  && rm -rf ~/Applications/Candra.app && mkdir -p ~/Applications \
  && ditto -x -k "$TMPDIR/Candra-macos-arm64.zip" ~/Applications
```

`gh` downloads don't set the quarantine flag, so the app opens normally. If you download the zip in a
browser instead, macOS quarantines it: move the app to `~/Applications`, then either choose Open Anyway in
System Settings → Privacy & Security, or run
`xattr -dr com.apple.quarantine ~/Applications/Candra.app`.

## AI agent setup

Candra asks your own AI CLI for the coaching. Supported: `claude` (Claude Code), `opencode` and `pi`.
Install one and sign in to it, then Candra finds it on your `PATH` (including mise shims and the usual
install folders such as `~/.local/bin`, `/opt/homebrew/bin`). To use a different one, or a specific
path, set it in Candra's Settings.

## Releasing

`make package` builds an ad-hoc signed arm64 `build/Candra-macos-arm64.zip`.
`make release VERSION=x.y.z` packages it and publishes it with `gh release create vx.y.z --generate-notes`.
(`make install` is separate: it keeps your Apple Development signing for local use.)

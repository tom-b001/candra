# Use your own AI agent

Let Candra work on any Mac without personal dotfiles, and package it so colleagues can install
and upgrade it with `mise` from GitHub Releases.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Builds on `docs/features/get-candor-feedback.md` (running an agent for analysis) and
  `docs/features/choose-the-hex-folder.md` (the Settings window).

## Rules

- Without a custom command, Candra detects an AI agent automatically in order:
  1. `~/.config/agents/bin/agentcmd` (keeps existing dotfiles setups working unchanged).
  2. `claude` (`claude -p --model opus`).
  3. `opencode` (`opencode run`).
  4. `pi` (`pi -p`).
- Auto-detection searches the same expanded `PATH` Candra uses to run agents, including
  `~/.local/share/mise/shims` so tools installed with `mise` are found when Candra is launched
  from the Dock.
- If `agentcmd` is present and fails, Candra reports its error rather than silently falling back.
- If no agent is found in automatic mode, analysing fails with a plain message naming `claude`,
  `opencode` and `pi`, and pointing to Settings.
- You can set a custom AI command in Settings (for example `pi -p --model ...`). It overrides
  automatic detection straight away and is remembered across quitting and reopening Candra.
- Clearing the custom command or pressing **Use automatic** forgets the override and goes back
  to automatic detection.
- A custom command is split into words at spaces (single or double quotes keep words together; no backslash escapes or variables), and a leading `~` is expanded.
- Commands invoking `claude` or `pi` receive the prompt on stdin; other commands receive it as
  the last argument.
- `make release VERSION=x.y.z` builds an ad-hoc signed Apple Silicon (`arm64`) Release app, zips
  it as `Candra-macos-arm64.zip` and publishes a GitHub Release. `make install` keeps using the
  configured Apple Development team for local installs.

## Contract

None changed (`contract/feedback.md` is unchanged).

## Design

- `CandraCore` owns `AgentCommandSetting` (remembered in `UserDefaults` under `AgentCommand`,
  mirroring `HexFolderSetting`) and `AgentCommand.resolve(...)`, which checks the custom
  command first, then `agentcmd`, then `claude` / `opencode` / `pi` on the expanded `PATH`.
- `AgentProcess` adds `~/.local/share/mise/shims` to its `PATH` and sends prompts on stdin for
  both `claude` and `pi`.
- The Settings window (`App/SettingsView.swift`) adds an **AI command** row below **Hex folder**:
  a text field for an optional custom command, a **Use automatic** button (disabled while on
  automatic) and a caption showing the command Candra will run (or that no agent was found, or
  that a custom command's program can't be found). `App/AgentCommandModel.swift` backs the row:
  it detects the automatic command once each time Settings opens, off the main thread, and only
  looks up (never runs) a custom command as you type.
- `Makefile` adds `package` (ad-hoc signed arm64 Release + `ditto` zip) and `release` (calls
  `package` then `gh release create`). `README.md` documents installing and upgrading via `mise`
  (`github:tom-b001/candra`) and `gh release download`.

## Key decisions

- **Auto-detect with a custom override, not a fixed preset picker.** Works out of the box for
  `claude`, `opencode` and `pi`, while letting anyone pass `--model` or other flags without a
  rebuild.
- **Stdin for `pi` as well as `claude`.** Both CLIs accept piped stdin in print mode, avoiding
  command-line length limits on long transcripts.
- **Ad-hoc signed `arm64` zip on GitHub Releases.** Installs via `mise` or `gh` skip macOS
  quarantine and need no Xcode or paid Developer ID.

## Manual checks

- Open Settings (⌘,): the AI command row sits cleanly under Hex folder, shows the detected
  command when blank, enables **Use automatic** when a custom command is entered, and reverts
  when cleared or reset.

## Spec

`CandraCore/Tests/CandraSpecs/UseYourOwnAgentSpecs.swift`.

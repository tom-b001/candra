# Choose the Hex folder

Optional. Point Candra at a different folder of Hex transcripts in Settings. Without a choice
it reads `~/Documents/Hex Meetings`, as today.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Builds on `docs/features/see-your-meetings.md` (the list, the missing-folder message, watching).

## Rules

- The Hex folder is the default one until you choose another. The choice is remembered across
  quitting and reopening Candra.
- Choosing a folder switches straight away: the list shows that folder's meetings and nothing
  from the old one, and Candra watches the new folder (a transcript saved there appears without
  a restart). No restart.
- Switching closes the open meeting, since it may not exist in the new folder.
- "Use default" goes back to `~/Documents/Hex Meetings`, and forgets the choice.
- A chosen folder that later goes missing is not replaced: Candra keeps the setting and says it
  can't find the Hex folder, naming the chosen path. You fix it in Settings. It never falls back
  to the default silently. This holds while Candra is open too: when the folder is deleted, the
  message appears and the stale list goes. Moving it to the Trash counts as missing. If the folder
  comes back, the list returns and the message goes. The same holds if it is missing at launch and
  appears later: no relaunch needed.
- Saved feedback stays as it is. It is keyed by transcript file name, so it shows for any meeting
  with that file name, whichever folder it is in. Nothing is moved or deleted.
- Candra still never writes to the chosen folder.
- Launching with `-HexFolder <path>` still overrides the setting, for trying synthetic transcripts.

## Contract

None changed (`contract/hex-transcript.md` is the same in any folder).

## Design

- `CandraCore` owns the setting: the chosen folder (or none), remembered in `UserDefaults`
  under the existing `HexFolder` key, so the launch argument override keeps working.
- Choosing or resetting swaps the library, restarts the watcher and clears the open meeting.
- The SwiftUI app adds a standard Settings window (⌘,) with one "Hex folder" row: the current
  path, a **Choose…** button (the macOS folder panel) and **Use default** (disabled while on the
  default). Mockup: `mockup.html`.

## Key decisions

- **Folder panel, not a typed path.** No malformed paths; a chosen folder always exists when picked.
- **Missing chosen folder is reported, not replaced.** A silent fallback could show the wrong meetings.
- **Feedback is left alone on a switch.** Hex file names are date-based, so clashes are unlikely.

## Manual checks

- Open Settings (⌘,): the row shows the current folder, Choose… opens the folder panel, and
  picking a folder reloads the list at once. Use default goes back. It looks like a normal Mac
  Settings pane.

## Spec

`CandraCore/Tests/CandraSpecs/ChooseTheHexFolderSpecs.swift`.

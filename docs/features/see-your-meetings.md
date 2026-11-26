# See your meetings

Open Candra and see your Hex meetings, newest first. This is the walking skeleton: the first
runnable app and the acceptance harness.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Hex transcripts in `~/Documents/Hex Meetings/*.md`. The format is in `contract/hex-transcript.md`.

## Rules

- The list shows every Hex transcript in the Hex folder, newest first.
- Each meeting shows its date, start time, duration and title.
- Sorting uses the `Date` in the transcript header, not the file's modified time.
- Files that aren't Hex transcripts are skipped silently. That covers other file types, and
  markdown without the Hex `Date` and `Duration` header.
- If the Hex folder doesn't exist, Candra says where it looked, rather than showing an empty list.
- A transcript Hex saves while Candra is open appears without a restart, because Candra watches
  the folder.
- Candra never writes to the Hex folder.

## Contract

`contract/hex-transcript.md` describes the format:
- An H1 title.
- `- **Date:** <weekday, month day, year, h:mm AM/PM>`.
- `- **Duration:** <mm:ss or h:mm:ss>`.
- A `## Transcript` section of turns: `**You** · mm:ss` or `**Them** · mm:ss`, followed by the text.

## Design

- `CandraCore` exposes the meeting library: list the meetings and watch for changes.
- The SwiftUI app shows the list.
- The Hex folder is fixed to `~/Documents/Hex Meetings`. Specs pass a temporary folder.

## Key decisions

- **Watch the folder (FSEvents) rather than refresh on app focus.** It's cheap and new meetings
  appear straight away.
- **Sort by the header date.** The file's modified time changes when a file is copied or edited.

## Manual checks

- Build and open `Candra.app`. It lists today's real meeting, and the Documents-folder prompt
  appears once only, not again after a rebuild.

## Spec

`CandraCore/Tests/CandraSpecs/SeeYourMeetingsSpecs.swift`. The worker may adjust the path to fit the package layout.

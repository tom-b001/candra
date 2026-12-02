# Rename a meeting

Hex titles are often just "Meeting". You can give a meeting a name of your own in Candra; Hex's file is never touched.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Builds on `docs/features/see-your-meetings.md` and `docs/features/keep-your-feedback.md` (Candra's own folder).

## Rules

- Right-click a meeting in the list: **Rename…** and **Reset to Hex name**.
- Rename… edits the name in the row. Enter saves, Esc cancels. Clicking away saves, as in Finder. A blank name, or
  the name Hex already shows, leaves no override.
- The name shows wherever the meeting's title shows (list and detail header) and is the "Meeting:" line of the
  analysis prompt.
- The name is kept in Candra's own folder (`titles.json` in `~/Library/Application Support/Candra/`, keyed by the
  transcript's file name), survives quitting Candra and never changes the Hex folder.
- Sorting, dates and feedback are unchanged.
- If the name can't be saved (including when `titles.json` exists but can't be read, which is never overwritten), the
  rename isn't applied and Candra says so.
- Line breaks in a name become spaces.

## Design

- `TitleStore` (CandraCore) reads and writes `titles.json`. `MeetingLibrary` applies the names to the meetings it
  lists and opens; `MeetingShelf.rename` saves one and refreshes the list and the open meeting.

## Key decisions

- **Names follow the transcript's file name, not the Hex folder**, like feedback does.
- **One `titles.json`, not a file per meeting**, because the list needs every name at once.

## Manual checks

- M1: right-click a meeting, rename it, see it in the list and the header; reset it.

## Spec

`CandraCore/Tests/CandraSpecs/RenameAMeetingSpecs.swift`.

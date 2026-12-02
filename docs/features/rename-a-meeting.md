# Rename a meeting

Hex titles are often just "Meeting". You can give a meeting a name of your own in Candra; Hex's file is never touched.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Builds on `docs/features/see-your-meetings.md` and `docs/features/keep-your-feedback.md` (Candra's own folder).

## Rules

- Right-click a meeting in the list: **Rename…** and **Reset to Hex name**.
- Rename… edits the name in the row. Enter saves, Esc cancels. A blank name resets.
- The name shows wherever the meeting's title shows (list and detail header) and is the "Meeting:" line of the
  analysis prompt.
- The name is kept in Candra's own folder (`titles.json` in `~/Library/Application Support/Candra/`, keyed by the
  transcript's file name), survives quitting Candra and never changes the Hex folder.
- Sorting, dates and feedback are unchanged.
- If the name can't be saved, the rename isn't applied and Candra says so.

## Design

- `TitleStore` (CandraCore) reads and writes `titles.json`. `MeetingLibrary` applies the names to the meetings it
  lists and opens; `MeetingShelf.rename` saves one and refreshes the list and the open meeting.

## Manual checks

- M1: right-click a meeting, rename it, see it in the list and the header; reset it.

## Spec

`CandraCore/Tests/CandraSpecs/RenameAMeetingSpecs.swift`.

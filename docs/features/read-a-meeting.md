# Read a meeting

Click a meeting in the list and read its transcript: title, date, duration and every turn.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Builds on `docs/features/see-your-meetings.md` (the list).
- Hex transcript format: `contract/hex-transcript.md`.

## Rules

- Picking a meeting in the list shows its transcript beside the list (sidebar + detail).
- The detail shows the meeting's title, date, start time and duration, then its turns in the order Hex wrote them.
- Each turn shows its speaker (`You` / `Them`), its timestamp and its text.
- Every turn stays separate, even when the same speaker has several in a row. Each keeps its own timestamp.
- A turn's text keeps its line breaks.
- Timestamps show as `mm:ss`, or `h:mm:ss` from an hour, like the duration.
- A meeting with no turns still opens, with its header and "Nothing was said in this meeting".
- Long meetings stay smooth: opening one and scrolling it feels instant, even for a multi-hour transcript with thousands of turns.
- Candra never writes to the Hex folder.

## Contract

Edit to `contract/hex-transcript.md` (approved):
- A turn timestamp is `mm:ss`, or `h:mm:ss` for turns past an hour.
- A turn's text is every line after its header line up to the next turn header, without leading and trailing blank lines. Inner line breaks are kept.
- A transcript with no `## Transcript` section, or no turns in it, has zero turns.

## Design

- `Meeting` gains `turns` (speaker, offset in seconds, text), parsed from the transcript text.
- `CandraCore` exposes opening one meeting by its file name from the library.
- The app's list becomes a sidebar; the detail pane shows the transcript. Mockup: `mockup.html`.

## Key decisions

- **Turns render lazily.** One row per turn in a lazy list with stable ids (the turn's position), never one giant `Text`. Parsing happens off the main thread, so opening a long meeting doesn't freeze the window.
- **Turns are not merged or reflowed.** Each turn's timestamp is what later "jump to this moment" links to.
- **Turn offsets are seconds, not text,** so formatting lives in one place.

## Manual checks

- Open `Candra.app`, click today's real meeting: the transcript appears beside the list and long ones scroll.
- Make a synthetic 3-hour transcript (several thousand turns) in a scratch folder and open Candra on it
  (`open -n build/DerivedData/Build/Products/Debug/Candra.app --args -HexFolder <folder>`): it opens without a beat of lag and scrolls smoothly, including dragging the scroll bar to the end.

## Spec

`CandraCore/Tests/CandraSpecs/ReadAMeetingSpecs.swift`.

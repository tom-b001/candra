# Analyse someone else

Let you run Radical Candor coaching on the other person (or any named person in a group call)
as well as on yourself, saving each person's feedback separately so analysing someone else never
overwrites your own — or another person's — coaching.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Contract: `contract/feedback.md` (updated `moments[].timestamp` rule).
- Mockup: `mockup.html` (approved).
- Builds on `docs/features/get-candor-feedback.md` and `docs/features/keep-your-feedback.md`.

## Rules

- Every meeting defaults to analysing **You** (unchanged from today).
- You can pick **Them** (unnamed, for 1:1s) or **Someone else…** with a name or role (e.g.
  `Alex` or `the reviewer`) for multi-person calls.
- When analysing **Them** (unnamed):
  - The AI is asked to coach `Them` (noting in `reliability` if `Them` merges multiple speakers
    that can't be cleanly separated).
  - Moments must cite timestamps of `Them`'s turns.
  - A meeting where only `You` spoke says there is nothing of theirs to analyse and does not
    call the AI.
- When analysing a **named person / role**:
  - The name/role is passed to the AI, which is told to lower `reliability` and say so if it
    cannot reliably tell that speaker apart.
  - Moments may cite any turn's timestamp in the meeting (so recordings where audio echoed across
    `You`/`Them` labels still work). A meeting with no turns at all is not sent to the AI.
- Feedback is saved **per subject** for each meeting:
  - `You` stays in `<fileName>.json` (backwards-compatible with all existing saved feedback).
  - `Them` (unnamed) saves in `<fileName>.them.json`.
  - Each named person saves in their own file (`<fileName>.subject-<slug>.json`, storing the
    display name alongside the feedback), so `You`, `Alex`, and `Sam` all stay saved side by side.
  - Re-analysing the same subject replaces only that subject's saved feedback.
  - Switching between subjects shows that subject's own state without losing any other's.
- The meeting list's analysed mark always reflects **Your** feedback only. Analysing `Them` or
  a named person does not add or change the meeting's mark in the list.

## Contract

`contract/feedback.md`:
- `moments[].timestamp`: must equal the offset of one of the allowed turns for the analysed
  subject (`You`'s turns for You; `Them`'s turns for Them; any turn in the meeting for a named
  person/role).

## Design

- `CandraCore` adds `AnalysisSubject` (`you` | `them` | `named(String)`) and scopes `Analyst`,
  `AnalysisSession`, and `FeedbackStore` by subject (defaulting to `.you` so existing callers
  and specs stay unchanged). `FeedbackStore` also lists saved subjects (with their overall
  quadrant) for a meeting.
- `Prompt.swift` adapts the instructions and allowed-timestamp list for `.them` and `.named`,
  including explicit guidance to drop `reliability` when speakers can't be cleanly separated.
- `App/MeetingDetailView.swift` adds a compact subject menu beside **Analyse** (`You`,
  `Them (1:1)`, saved people for this meeting with quadrant dots, and `Someone else…` opening a
  small popover with a name/role field).
- `App/FeedbackPane.swift` shows a subtle `Feedback for <subject>` banner when viewing someone
  other than `You`.
- `App/FeedbackModel.swift` tracks state per `(fileName, subject)` and keeps `overall(of:)`
  reading `.you` only.

## Key decisions

- **Per-subject storage, not a single `Them` slot.** Prevents analysing a second person in a
  group meeting from wiping out the first person's coaching.
- **User types the name/role, no auto-speaker-detection.** Avoids unreliable regexes and extra
  AI calls; once analysed, the person stays in that meeting's subject menu.
- **Any-turn timestamps for a named person.** Handles messy room/echo recordings where the other
  person's audio bled into `You`, while still guaranteeing every quote lands on a real
  transcript line.
- **Meeting list mark stays `You`-only.** Prevents someone else's quadrant from showing as your
  own mark in the meeting list.

## Manual checks

- Open a meeting: the compact `You ▾` menu sits cleanly beside **Analyse** with no extra clutter
  on `You`. Opening it shows `You`, `Them (1:1)`, any saved people for that meeting with quadrant
  dots, and `Someone else…`. Typing a name in the popover analyses that person, shows the
  `Feedback for <name>` banner, keeps Your feedback and other saved people intact, and leaves the
  meeting list mark on `You` only. Clicking a moment or dot jumps to the transcript line.

## Spec

`CandraCore/Tests/CandraSpecs/AnalyseSomeoneElseSpecs.swift`.

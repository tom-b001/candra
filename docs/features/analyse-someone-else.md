# Analyse someone else

Let you run Radical Candor coaching on the other person in the meeting (Them) as well as on
yourself, saving each one's feedback separately so analysing Them never overwrites your own
coaching.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Contract: `contract/feedback.md` (`moments[].timestamp` rule per subject).
- Builds on `docs/features/get-candor-feedback.md` and `docs/features/keep-your-feedback.md`.

## Rules

- Every meeting defaults to analysing **You** (unchanged from today).
- In both views the feedback calls the recorder "you"/"your", never `You`/`You's` as a name.
- You can pick **Them** instead. The subject menu lists only `You` and `Them`.
- When analysing **Them**:
  - The AI is told to treat `Them` as one person and to write about them in natural English as
    "they", "them" and "their", never `Them` as a name ("They challenged…", not "Them
    challenged…").
  - The recorder is "you" in the feedback, never `You` as a name; the tips and pointers say what they
    could have done rather than giving them orders.
  - Moments must cite timestamps of `Them`'s turns.
  - A meeting where only `You` spoke says there is nothing of theirs to analyse and does not
    call the AI.
- Feedback is saved **per subject** for each meeting:
  - `You` stays in `<fileName>.json` (backwards-compatible with all existing saved feedback).
  - `Them` saves in `<fileName>.them.json`.
  - Re-analysing a subject replaces only that subject's saved feedback.
  - Switching between subjects shows that subject's own state without losing the other's.
- The meeting list's analysed mark always reflects **Your** feedback only. Analysing `Them`
  does not add or change the meeting's mark in the list.

## Contract

`contract/feedback.md`:
- `moments[].timestamp`: must equal the offset of one of the allowed turns for the analysed
  subject (`You`'s turns, except echoes of the room, for You; `Them`'s turns for Them).

## Design

- `CandraCore` has `AnalysisSubject` (`you` | `them`) and scopes `Analyst`, `AnalysisSession`
  and `FeedbackStore` by subject (defaulting to `.you` so existing callers and specs stay
  unchanged).
- `Prompt.swift` adapts the instructions, the owner wording ("their") and the
  allowed-timestamp list for `.them`.
- `App/MeetingDetailView.swift` has a compact subject menu beside **Analyse** (`You`, `Them`,
  each with a quadrant dot once analysed).
- `App/FeedbackPane.swift` shows a subtle `Feedback for Them` banner when viewing Them.
- `App/FeedbackModel.swift` tracks state per `(fileName, subject)` and keeps `overall(of:)`
  reading `.you` only.

## Key decisions

- **Per-subject storage.** Analysing Them never wipes out your own coaching.
- **You and Them only.** Hex only labels speakers `You` and `Them`, so the menu offers just
  those two.
- **Them is one person, written as they/them/their.** Reads naturally in the feedback.
- **Meeting list mark stays `You`-only.** Prevents their quadrant from showing as your own mark
  in the meeting list.

## Manual checks

- Open a meeting: the compact `You ▾` menu sits cleanly beside **Analyse**. Opening it shows
  only `You` and `Them`. Analysing Them shows the `Feedback for Them` banner, refers to them as
  "they", keeps Your feedback intact, and leaves the meeting list mark on `You` only. Long,
  multi-line Why and Pointer text wraps fully, never truncated. Clicking a moment or dot jumps to
  the transcript line.

## Spec

`CandraCore/Tests/CandraSpecs/AnalyseSomeoneElseSpecs.swift`.

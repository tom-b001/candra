# Keep your feedback

Feedback survives quitting Candra, opens instantly, and the meeting list shows which meetings you have analysed.

## Inputs

- Architecture: `docs/architecture/overview.md` (Feedback store). Glossary: `CONTEXT.md`.
- Builds on `docs/features/get-candor-feedback.md` (its "Feedback lives in memory" rule is replaced by this one), `docs/features/see-your-meetings.md` (the list) and `contract/feedback.md` (the saved shape).

## Rules

- A successful analysis is saved at once, in `~/Library/Application Support/Candra/`, as one JSON file per transcript, named after the transcript's file name. Candra still never writes to the Hex folder.
- Reopening Candra, or opening a meeting, shows its saved feedback without calling the AI. The AI is still called only when you press Analyse.
- Analysing again replaces the saved feedback, but only when the new run succeeds. A failed run (agent error, rejected answer) shows its error as today and leaves the saved file alone, so the old feedback is back next time. A cancel leaves everything as it was, including a "couldn't be saved" note. Only the agent-error case has a spec (S5); the others share its code path.
- The list marks each analysed meeting with a small dot in its verdict's colour (worked out from the moments, `docs/features/verdict-from-the-moments.md`). Un-analysed meetings have no mark. The mark appears as soon as an analysis finishes, and is hidden while a re-run is in progress (a cancel brings it back).
- A saved file that can't be read (damaged, or from an older format) counts as not analysed (feedback saved before headlines still loads, `docs/features/verdict-from-the-moments.md`): no error, no partial feedback. The next Analyse overwrites it.
- Feedback for a transcript that has left the Hex folder is kept but isn't listed.
- If saving fails (e.g. the folder can't be written), the new feedback still shows and Candra says it couldn't be saved. It is not marked analysed after a relaunch.
- Saved feedback is not checked against the transcript's current text: if Hex rewrites a transcript, the feedback stays.

## Contract

No change to `contract/feedback.md`. The saved file holds the feedback exactly as `Feedback` encodes it (the same shape the AI returns, plus nothing). A file that doesn't pass the same checks as an answer (apart from the meeting's turn times) counts as unreadable.

## Design

- `FeedbackStore` in `CandraCore`: save and load by file name, over a folder (injectable; specs use a temporary one; default Application Support/Candra). Writes are atomic.
- `AnalysisSession` takes a store: an unknown meeting loads its saved feedback as `.result`; a successful run saves before it shows. The list asks the session for each meeting's overall (`overall(of:)`), loading only the rows it shows.
- App: `FeedbackModel` uses the default store; the list rows show the marker (`mockup.html`).

## Key decisions

- **Plain JSON per transcript, no database** (architecture overview). Easy to inspect and delete by hand.
- **Failure never destroys saved feedback**: a wrong or missing answer shouldn't cost you a good one.
- **No staleness check**: transcripts are written once by Hex.

## Manual checks

- S9: the marker dot reads clearly in the list and its colour matches the overall badge. Quit and reopen the app: the markers and feedback are all there.

## Spec

`CandraCore/Tests/CandraSpecs/KeepYourFeedbackSpecs.swift`.

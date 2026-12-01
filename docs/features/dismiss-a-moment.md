# Dismiss a moment

Sometimes a moment is plainly wrong: it quotes a garbled line, an echo the filter missed, or a mis-transcribed word.
You can dismiss it, so it stops counting, and bring it back if you change your mind.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Builds on `docs/features/verdict-from-the-moments.md`, `docs/features/see-where-your-moments-fell.md` and
  `docs/features/keep-your-feedback.md`.
- Contract: `contract/feedback.md` is unchanged (dismissals are Candra's own, never part of the AI's answer).
- Found on real meetings: a moment based on a garbled echo or a mis-transcribed line skewed the verdict.

## Rules

- Each moment card has a quiet **Dismiss** (an × in its corner on hover, and "Dismiss Moment" in its context menu).
- A dismissed moment leaves the moment list and the 2×2. The other moments keep their numbers.
- The verdict, the breakdown and the 2×2's emphasised quadrant are worked out from the moments still shown; so is the
  meeting list's mark (and the Them menu's dot).
- With moments dismissed, the Moments heading shows "N dismissed · Show". Show lists them in place, faded, each with
  **Restore** (and "Restore Moment" in its context menu); Hide puts them away again.
- The AI's headline, summary and tips stay as it wrote them (its words for the whole meeting); only what Candra works
  out from the moments changes.
- If every moment is dismissed there is nothing left to judge: the feedback says so and suggests Analyse again, with no
  verdict, headline or 2×2. The meeting list has no mark for it.
- Dismissals are kept per meeting and subject (You and Them apart), survive quitting Candra, and are cleared when
  Analyse again succeeds (the new answer's moments all show). A cancelled or failed run leaves them alone.
- If dismissing can't be saved, the feedback says so (until a later dismiss or restore is saved); the dismissal holds
  until Candra quits.

## Design

- `CandraCore/Sources/CandraCore/Dismissal.swift`: `Feedback.without(momentsAt:)` (the feedback as judged, from the
  moments still shown), the "N dismissed" text and the nothing-left message.
- `FeedbackStore.loadDismissed` / `saveDismissed`: a file beside the feedback's, `<transcript file name>.dismissed.json`
  for You and `.them.dismissed.json` for Them, holding the dismissed moments' places in the feedback's moments
  (`{"moments":[0,2]}`). None dismissed removes the file; a damaged one counts as none.
- `AnalysisSession.dismissed(in:)`, `dismiss(momentAt:of:)`, `restore(momentAt:of:)`; `overall(of:)` uses the moments
  still shown, nil when none are. A successful run clears the dismissals before saving the new feedback.
- `QuadrantPlot(_:dismissed:)` leaves out dismissed moments' dots, keeping the others' numbers.
- App: `FeedbackModel` mirrors the dismissals; `FeedbackPane` filters the list, draws the hover × and the
  "N dismissed · Show" line; the transcript highlights only the moments still shown.

## Key decisions

- **A file beside the feedback, not a field in it**: the saved feedback stays exactly what the AI answered, and the
  answer can't carry dismissals in by accident.
- **Moments are named by their place in the answer**, not their time, so two moments on one line stay apart; places
  only need to hold until the next answer, which clears them.
- **Dismissed moments keep their numbers**, so restoring one doesn't renumber the list and the 2×2.

## Manual checks

- M1: on the 10:01 meeting, dismiss a moment and restore it; the 2×2, verdict and breakdown update each time.

## Spec

`CandraCore/Tests/CandraSpecs/DismissAMomentSpecs.swift`.

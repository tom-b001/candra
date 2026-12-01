# Verdict from the moments

The overall verdict is worked out from the moments, not taken from the AI, and the feedback leads with a headline
written for this meeting instead of the same fixed sentence every time.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Builds on `docs/features/get-candor-feedback.md`, `docs/features/see-where-your-moments-fell.md` and
  `docs/features/keep-your-feedback.md`.
- Contract: `contract/feedback.md` (`overall.quadrant` ignored, `overall.headline` added; approved in candra-8cn.8).
- Found on real meetings: every saved analysis said Radical Candor overall, even when most moments disagreed (3 Ruinous
  Empathy and 2 Radical Candor came back as Radical Candor).

## Rules

- The **verdict** (the overall quadrant) is the quadrant with the most moments, even when the other moments are
  stronger (3 mild Radical Candor and 2 strong Ruinous Empathy give Radical Candor).
- A tie for the most goes to the quadrant where the mean care and mean challenge of all the moments fall, if that is
  one of the tied quadrants. A mean must be above 0.5 to count as high; exactly 0.5 counts as low (the care or the
  challenge didn't come through clearly), so a tie never rounds up to Radical Candor. If the mean falls in none of the
  tied quadrants, the first of them in the 2×2's order wins (Radical Candor, Ruinous Empathy, Obnoxious Aggression,
  Manipulative Insincerity).
- The AI's own `overall.quadrant` is still accepted (and may be missing or not one of the four) but never used.
- The verdict drives everything that showed the overall quadrant: the badge, the quadrant at full strength on the 2×2,
  the meeting list's mark and the Them menu's dot.
- Under the headline, a quiet breakdown counts the moments in each quadrant, e.g. "3 Ruinous Empathy · 2 Radical
  Candor": only quadrants with moments, most first; equal counts keep the 2×2's order (Radical Candor, Ruinous Empathy,
  Obnoxious Aggression, Manipulative Insincerity).
- The AI writes a **headline**: one short line (about 12 words at most) for this meeting that names the pattern of its
  moments, e.g. "Pushed hard on cost, but the 'crazy' remarks cost goodwill". The prompt asks that it fits the moments
  (a mostly harsh meeting isn't called caring). An answer without one, or with a blank one, is rejected.
- Feedback saved before this change has no headline. It still loads, with the computed verdict, and shows the standard
  sentence for that verdict instead ("You cared, but held back the challenge.").
- The summary stays under the headline.

## Contract

Edit `contract/feedback.md` (approved in candra-8cn.8):

| Field | Rule |
|---|---|
| `overall.quadrant` | optional and ignored; Candra works out the verdict from the moments |
| `overall.headline` | one short line (about 12 words at most) naming this meeting's pattern, non-empty; required in an answer, optional in feedback saved before candra-8cn.8 |

## Design

- `CandraCore/Sources/CandraCore/Verdict.swift`: `Feedback.verdict` (the most-moments rule and its tie-breaks, in one
  place; a mean a rounding error above 0.5 still counts as 0.5), `Feedback.breakdown` and `breakdownText` (counts
  per quadrant, most first), `Feedback.headline(for:)` (the AI's headline, else the standard sentence), and `Quadrant.sentence(for:)` and
  `Quadrant.title` (moved from the app).
- `Feedback.Overall` no longer holds a quadrant; `headline` is optional so older saves decode. `Analyst` requires it
  in an answer; `FeedbackStore` doesn't.
- `QuadrantPlot.overall` and `AnalysisSession.overall(of:)` return the verdict. The app's `FeedbackPane` shows the
  verdict badge, the headline, the breakdown line and the summary.

## Key decisions

- **Most moments, not the mean** (Tom, after the first build): the verdict matches the biggest number in the breakdown beside
  it. The mean only breaks ties, because on its own it let a few extreme moments outvote the rest (3 Radical Candor
  and 2 Ruinous Empathy came out Ruinous Empathy).
- **Exactly 0.5 counts as low** in a tie, matching "above 0.5 is high" for moments and keeping ties from reading as
  praise.

## Manual checks

- M1: re-analyse real meetings: each headline reads as specific to its meeting and fits its moments; the badge, the
  full-strength quadrant and the breakdown match the dots on the 2×2.

## Spec

`CandraCore/Tests/CandraSpecs/VerdictFromTheMomentsSpecs.swift`.

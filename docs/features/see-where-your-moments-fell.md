# See where your moments fell

Your moments are plotted as dots on the Radical Candor 2×2, with the overall position marked. Clicking a dot jumps to that line in the transcript.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Builds on `docs/features/get-candor-feedback.md` (the feedback, its contract and the moment-to-transcript jump).

## Rules

- The 2×2 sits at the top of the feedback pane, inside the overall card: the badge on top, then the headline, summary and reliability on the left with the square plot beside them on the right, as in `mockup.html`. Only the two axis titles (no "less/more"). Challenge Directly runs left to right, Care Personally bottom to top (the standard layout: Ruinous Empathy top left, Radical Candor top right, Manipulative Insincerity bottom left, Obnoxious Aggression bottom right); each quadrant is tinted in its colour and named.
- Each moment is a dot at the position the AI gave it, in its quadrant's colour, numbered 1, 2, 3… in transcript order; each moment in the list carries its number in the same colour. Dots that would overlap are nudged apart, staying wholly inside their quadrant; a quadrant too crowded to relax seats its dots on a grid instead, so up to 25 in one quadrant never touch (beyond 25 they may).
- The verdict (`docs/features/verdict-from-the-moments.md`) is the quadrant shown at full strength, with its name bold; the other three are faded. No separate marker.
- Hovering a dot shows its time and quote. Clicking it does what clicking its moment does: the transcript scrolls to the line and highlights it, and the moment's card is marked.
- The numbers only place the marks. They are never shown as text (hover, list or elsewhere): there is still no score.
- Where a mark sits inside a quadrant means "somewhat more or less", not a measurement.
- Low reliability: the 2×2 is shown as usual; the reliability line already says how far to trust it.
- Clicking a moment, a dot or a timestamp always lands on the right transcript line, however long the meeting and wherever the line is.

## Contract

Edit `contract/feedback.md` (approved). New fields (moments only; the overall is already a quadrant):

| Field | Rule |
|---|---|
| `moments[].care`, `moments[].challenge` | 0 to 1; required |

- Challenge Directly is the horizontal axis (more challenge is further right); Care Personally the vertical (more care is higher).
- A moment's quadrant must agree with its numbers: radical candor is high care and high challenge (both above 0.5), ruinous empathy high care and low challenge, obnoxious aggression low care and high challenge, manipulative insincerity both below. Exactly 0.5 counts as neither side and is rejected.
- Out of range, missing or disagreeing values reject the whole answer, as other contract breaks do. The prompt asks for them.

## Design

- `CandraCore` gets a `QuadrantPlot` (the verdict and the numbered dots, each with its position, quadrant and timestamp) built from `Feedback`, and the pick of a dot, which gives the same selection as picking its moment. The app draws it; no logic in the view.
- Feedback is saved by `docs/features/keep-your-feedback.md`.
- The scroll fix: the transcript is a lazy `List`, so scrolling to a far row lands on estimated heights. Confirmed on the real meetings (far jumps missed by up to ~5,700 pt). Each jump now scrolls without animation, three passes 50 ms apart, so the later passes land on the measured rows; a new click cancels the previous landing.

## Key decisions

- **The AI gives care and challenge as numbers** so the 2×2 is a real plot. The cost is that numbers look more precise than they are, so they are never shown and the quadrant must agree with them.
- **Quadrant and numbers must agree** so a dot can never sit in the wrong colour.

## Manual checks

- S27: open `Candra.app` on a real analysed meeting: the 2×2 matches `mockup.html`; dots are numbered like the list; the overall quadrant is at full strength and the others faded; hover shows time and quote; no number appears.
- M1 (S1): on a long meeting with 20+ moments, every numbered dot is readable.
- S28: on a long meeting, click moments, dots and timestamp links, far and near, including the same one twice: the transcript always lands on that line, highlighted.

## Spec

`CandraCore/Tests/CandraSpecs/SeeWhereYourMomentsFellSpecs.swift`.

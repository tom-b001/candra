# Coaching principles

How Candra's candor analysis should judge a meeting. These came from a hand-run trial on one
real 1:1 transcript. They shape the prompt, the feedback schema and the specs for the analysis
feature.

## The goal: truthful and kind

The feedback has to be **true** first. It should also be warm, and it should lead with what went
well. When truth and comfort pull apart, truth wins. Candra should show the same Radical Candor it
coaches: care personally, challenge directly.

## Rules

1. **Every claim cites a moment.** A quote and a timestamp, or it isn't said. This stops the
   model inventing labels the transcript doesn't support.
2. **Say what the words can't show.** A transcript has no tone, body language or reactions.
   Phrase findings as "the transcript shows…", and never claim to know intent.
3. **Don't change a quadrant because the user objects.** If the user disagrees, re-check the quote.
   Change the answer only if the quote doesn't support it.
4. **Don't overreach either.** A single missed moment is "one moment to look at". It isn't a label
   for the whole meeting. The overall quadrant shouldn't be set by the weakest moment.
5. **Same evidence for praise and criticism.** Praise must be specific, and criticism mustn't be
   softened into vagueness.
6. **Judge against what the meeting needed.** A routine check-in where things are going well has
   little to challenge. Leaning warm there is right. Don't mark down for not criticising what
   didn't need it.
7. **Only label what the quote supports.** For example, don't call something Manipulative
   Insincerity because a concern was voiced and then dropped. That is a missed follow-through,
   not insincerity.
8. **Flag every moment that needed work, give next steps.** Read the whole meeting first; there is no
   quota of moments or balance of praise and problems. Lead with the good in the summary's tone only.
9. **Next steps are concrete.** For example, "ask what stops them", or "agree a date for the
   follow-up". Not "challenge more".
10. **Aim praise and challenge at the person's own behaviour.** Candra can note that a pattern
    is shared (a gap in how work is routed, for example), but it should separate that from what
    the user could do themselves.

## What a good result looks like

- A short headline naming the meeting's pattern, with a plain sentence of evidence and a reliability note. The
  overall quadrant isn't asked for: Candra works it out from the moments.
- Every coachable moment across the whole meeting, timestamped, with the quadrant, why, and a pointer only where it helps (none on a moment that went well).
- Two or three tips.
- A line about what the transcript can't show.

## Failure modes seen in the trial

- **Overreaching.** The first read gave a quadrant label that sounded like a grade, and attached
  a label (Manipulative Insincerity) the quote didn't support.
- **Caving.** After pushback the second read softened its points, including one that still held.
- **Generic checklist advice** ("ask for feedback") that didn't come from anything in the meeting.
- **Transcript noise.** Mis-heard names and overlapping speakers. Quotes are approximate, and the
  output should say so when speaker labels or words look unreliable.

## For the spec suite

Candidates for acceptance scenarios, using fake agent output:

- A feedback result with a moment that has no quote or timestamp is rejected.
- The overall quadrant is returned with a reliability, never a number.
- The analysis takes only the transcript, so nothing the user says afterwards can change the
  quadrant.

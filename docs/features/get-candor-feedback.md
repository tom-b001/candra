# Get candor feedback

Open a meeting, press **Analyse**, and get Radical Candor coaching on how you showed up.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- How the analysis judges: `docs/coaching-principles.md` (shapes the prompt; the rules below are what specs can check).
- Builds on `docs/features/read-a-meeting.md` (the opened meeting).
- Hex transcript format: `contract/hex-transcript.md`. Feedback format: `contract/feedback.md`.
- Out of scope, other epics: dots on the 2×2 (candra-2zr).

## Rules

- The AI is called only when you press **Analyse**, once per press. Opening a meeting never calls it.
- The prompt contains only the meeting (title, date, duration, turns with speaker and timestamp) and the coaching principles, plus the seconds of each of your turns as the only timestamps a moment may use (S19). Nothing you type afterwards can reach it, so pushback can't move a quadrant.
- The meeting detail shows the transcript and the feedback side by side, so both are on screen at once (the window has the room). Analyse sits in the header. Before any analysis the feedback pane says so and points at Analyse.
- The feedback pane is a fixed-width column that scrolls on its own; the transcript takes the rest and scrolls on its own. The moments' lines are lightly highlighted in the transcript. Clicking a moment scrolls the transcript to its line and highlights it more strongly. Every timestamp written in the feedback (summary, notes, why, tips; not the pointer) is a link that does the same: your turn at that time, else the turn under way then. Clock times ("9:30 AM") aren't links.
- While it runs, the feedback pane shows a spinner, the elapsed time and a **Cancel** button. Cancel stops the agent and leaves the previous state as it was.
- Feedback shows: the verdict (worked out from the moments) with the AI's headline, a breakdown of the moments per quadrant and one sentence of evidence (`docs/features/verdict-from-the-moments.md`); reliability as one line (low, medium or high), with its note and the meeting type behind a click, collapsed by default; the moments; 2–3 tips; and one line on what a transcript can't show.
- Each moment shows its timestamp, quote, quadrant, why and, if it has one, pointer, in transcript order. The prompt asks for a pointer only where it helps, and none on a moment that went well. A pointer is optional, and a blank one rejects the answer (S15–S17; S18 is the manual look).
- The prompt asks the AI to read the whole meeting before picking moments, with no target count and no balance of praise and problems: every distinct coachable moment, including the subject's own swearing, insults and dismissive remarks (not words they only quote), with repeats in one stretch grouped into one moment at its first turn. An answer needs at least one moment and has no upper limit.
- There is no score or number anywhere.
- Feedback is kept: switching meetings and back keeps it, and it is saved so it survives quitting (`docs/features/keep-your-feedback.md`). Pressing Analyse again replaces it.
- A meeting where You said nothing (no turns, only Them, or only echoes of the room) doesn't call the AI. Feedback says there is nothing of yours to analyse.
- If the agent command can't start or exits with an error, Candra says so with its last error line. No feedback is shown, and Analyse is offered again.
- If the AI's answer breaks the contract, Candra rejects the whole answer, says what was wrong in plain words and offers Analyse again. It never retries on its own and never shows a part of it.
- A moment's timestamp must be a timestamp of one of your turns that isn't an echo of the room (`docs/features/discount-room-echoes.md`). The quote text isn't matched against the transcript, because transcripts are noisy.
- Candra never writes to the Hex folder.

## Contract

New `contract/feedback.md` (approved): the JSON the AI must return.

| Field | Rule |
|---|---|
| `overall.headline` | one short line naming this meeting's pattern, non-empty (added in candra-8cn.8; see `verdict-from-the-moments.md`) |
| `overall.quadrant` | optional and ignored since candra-8cn.8: the verdict comes from the moments |
| `overall.summary` | one sentence of evidence, non-empty |
| `reliability.level` | `low`, `medium` or `high` |
| `reliability.note` | why, non-empty |
| `meetingType` | the AI's guess (1:1, stand-up, large hybrid…), non-empty text |
| `moments` | 1 or more (no upper limit), in transcript order |
| `moments[].timestamp` | seconds from the start; must equal the offset of one of the allowed turns for the analysed subject (see `docs/features/analyse-someone-else.md`; You's turns, except echoes of the room, for You) |
| `moments[].quote` | non-empty; approximate |
| `moments[].quadrant` | one of `radical-candor`, `ruinous-empathy`, `obnoxious-aggression`, `manipulative-insincerity` |
| `moments[].care`, `moments[].challenge` | 0 to 1, required, agree with the quadrant; see `contract/feedback.md` and `see-where-your-moments-fell.md` |
| `moments[].why` | non-empty |
| `moments[].pointer` | optional; left out when there is nothing useful to say (e.g. a moment that went well); `null` counts as left out. If present, non-empty text |
| `tips` | 2 or 3 non-empty strings |
| `cantShow` | one non-empty line on what the transcript can't show |

No numeric score field. Unknown extra fields are ignored. The answer may be wrapped in a markdown code fence, which Candra strips.

## Design

- `CandraCore` gets `Feedback` (Codable; validation against the meeting is candra-bdv.3), `Analyst` and a prompt builder. `Analyst.analyse(meeting)` runs the machine's agent command and returns feedback or a typed error (nothing of yours to analyse, agent failed with last error line, invalid answer with a reason, cancelled).
- The agent command is resolved as in `docs/features/use-your-own-agent.md` (a custom command, else `~/.config/agents/bin/agentcmd opus` (a JSON array to run), else `claude`, `opencode` or `pi`); the prompt goes in as the last argument, or on stdin when the command is `claude` or `pi`. Injectable, so specs use `FakeAgentCommand`.
- `AnalysisSession` in `CandraCore` holds the state per meeting, keyed by file name (idle, running with start time, result, error). A second Analyse on a meeting that is running is ignored; a cancelled run restores the previous state. Mockup: `mockup.html`.
- The app's `FeedbackModel` owns one session for the window, runs each Analyse as a task (Cancel cancels it, which stops the agent) and resolves the agent command inside the run, so finding no agent (or a failing `agentcmd`) shows as an error. The overall card's headline is the AI's line for the meeting (the verdict's standard sentence, e.g. "You cared and you challenged.", for feedback saved before headlines); the evidence is the AI's summary.

## Key decisions

- **Validation is strict and all-or-nothing.** A malformed answer is a failure, never partly shown, because a wrong confident verdict is worse than none.
- **No automatic retry**: nothing runs unless you press.
- **Enums for quadrant and reliability** so the app can colour them and later epics can plot them.
- **Timestamp as seconds** (like turn offsets), formatted in one place; it's what click-to-jump uses.

## Manual checks

- Open `Candra.app` on a real meeting (window wide): both panes show. Press Analyse: the spinner and elapsed time show, then the feedback; it reads kindly and cites real moments. Press Cancel on another run: it stops.
- Switch meetings and back: the feedback is still there.
- S18: on feedback with a mix of moments, those with a pointer show a "Pointer:" line under the moment; those without show no "Pointer:" line.

## Spec

`CandraCore/Tests/CandraSpecs/GetCandorFeedbackSpecs.swift`.

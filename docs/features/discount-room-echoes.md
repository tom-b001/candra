# Discount echoes of the room

When your microphone picks up the room, Hex labels other people's words as yours. Candra spots
those lines and leaves them out of your analysis, so your feedback is about what you said.

## Inputs

- Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`.
- Builds on `docs/features/get-candor-feedback.md` and `docs/features/read-a-meeting.md`.
- Contract: `contract/feedback.md` (`moments[].timestamp` for You leaves out echoes; approved in candra-8cn.6).
- Found on a real 100-minute meeting where most of your lines repeated the Them line just before.

## Rules

- An **echo** is one of your turns that closely repeats the turn just before it, when that turn is Them's. After
  lowering case, dropping punctuation and extra spaces, and writing numbers as digits ("twelve" as "12"), it is an
  echo when:
  - three of your words in a row are a stretch of Them's turn and at least 80% of your distinct words are Them's, or
    the two share most of their words (at least 60% of the distinct words in either);
  - or your words line up with Them's with at most one slip for every three of your words: a line of under six words
    with all of Them's turn, a longer one with a stretch of it that ends on your last word (a reply that goes on with
    its own words doesn't). A slip is a word that doesn't match, or one missed or added. A word matches with a letter
    wrong, added or missed (two in a word of six letters or more; numbers must be exact), and two words heard as one
    ("code base" / "codebase") match;
  - or your line is all of Them's turn (two words or more, allowing slips in words), then up to four more words, at
    least half of which are among the first six words of Them's turn just after.
- Hex may split Them's speech into turns around yours, so a repeat that starts in Them's turn may run on into Them's
  turn just after.
- A reply that starts with Them's words and goes on with your own is not an echo. A line of one or two words is an
  echo only when it is the start or the end of Them's turn, allowing slips in words: "Friday." after "Can we do
  Friday?" counts (one or two words carry little to coach), "Yes." after "Is that a yes or a no?" doesn't.
- Heavily garbled repeats and one- or two-word fragments can still get through; on the real 100-minute meeting about
  60 of 1,226 lines stay (1,169 left out, from 1,138), while clean meetings leave out the same 0–2 lines as before.
- Analysing You leaves echoes out of the prompt's transcript and out of the times a moment may use, so a moment at
  an echo is rejected. Them's turns are untouched.
- If every one of your turns is an echo, analysing You says there is nothing of yours to analyse and doesn't call
  the AI.
- When echoes were left out, the prompt says how many, and your feedback shows one quiet line above it: "Left out
  704 of your lines that repeat what someone else just said (your mic picked up the room)."
- The transcript hides echoes (Candra never edits the Hex file). A quiet line at its top says "1,169 echoed lines
  hidden · Show"; Show brings them back slightly dimmed and the line says "… shown · Hide". The choice is for every
  meeting and kept after quitting. A meeting without echoes has no such line.
- Clicking a moment or timestamp whose line is a hidden echo shows that line (dimmed) rather than jumping nowhere.
- Analysing Them is unchanged: its prompt keeps every line.

## Design

- `CandraCore/Sources/CandraCore/Echo.swift`: `Echo.repeats(_:_:)` is the rule; `Meeting.echoes` (positions of
  your echoed turns, worked out once when the meeting is made), `Meeting.echoNote`, `Meeting.echoBar(showingEchoes:)`
  and `Meeting.shownTurns(showingEchoes:revealing:)`.
- `EchoSetting` (in `HexFolderSetting.swift`) keeps Show/Hide under `ShowEchoes` in `UserDefaults`.
- `Analyst.allowedTimes` and `Analyst.prompt` skip echoes for You.
- The app hides or dims echoed rows in the transcript, with the Show/Hide line on top, and shows the note above your
  feedback.

## Key decisions

- **Discount, don't just warn** (Tom's call): feedback on other people's words is worse than less feedback.
- **The echo is worked out from the meeting, not saved with the feedback**, so the saved format stays the same.
  Feedback saved before this change also shows the note when the meeting has echoes.
- **Hide echoes by default** (Tom's call, candra-8cn.9): on a heavy-echo meeting the transcript otherwise reads
  every line twice.
- **Slips are allowed by lining your words up with Them's**, not by lowering the share thresholds, so short real
  replies that reuse a word of Them's stay yours.
- **Your longer line that only starts with Them's words is kept**: on real meetings those are your own replies
  ("Yeah." then "Yeah. I want to get to a point where…").

## Manual checks

- M1: open the heavy-echo meeting and analyse You: a quiet line says how many were left out. A clean meeting
  shows none.
- M2: open the heavy-echo meeting: the transcript reads without duplicates and the line on top says how many are
  hidden; Show brings them back dimmed, Hide hides them again. A clean meeting has no such line.

## Spec

`CandraCore/Tests/CandraSpecs/DiscountRoomEchoesSpecs.swift`.

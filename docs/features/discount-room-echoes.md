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
  lowering case and dropping punctuation and extra spaces, it is an echo when three of your words in a row are a
  stretch of Them's turn and at least 80% of your distinct words are Them's, or when the two share most of their
  words (at least 60% of the distinct words in either). Hex may split Them's speech into turns around yours, so a
  repeat that starts in Them's turn may run on into Them's turn just after.
- A reply that starts with Them's words and goes on with your own is not an echo. A line of one or two words is an
  echo only when it is the start or the end of Them's turn: "Friday." after "Can we do Friday?" counts (one or two
  words carry little to coach), "Yes." after "Is that a yes or a no?" doesn't.
- Transcription slips ("12 people" / "twelve people") can still let a few echoes through (candra-8cn.9).
- Analysing You leaves echoes out of the prompt's transcript and out of the times a moment may use, so a moment at
  an echo is rejected. Them's turns are untouched.
- If every one of your turns is an echo, analysing You says there is nothing of yours to analyse and doesn't call
  the AI.
- When echoes were left out, the prompt says how many, and your feedback shows one quiet line above it: "Left out
  704 of your lines that repeat what someone else just said (your mic picked up the room)."
- The transcript still shows every line (Candra never edits the Hex file); echoes are slightly dimmed.
- Analysing Them is unchanged: its prompt keeps every line.

## Design

- `CandraCore/Sources/CandraCore/Echo.swift`: `Echo.repeats(_:_:)` is the rule; `Meeting.echoes` (positions of
  your echoed turns, worked out once when the meeting is made) and `Meeting.echoNote`.
- `Analyst.allowedTimes` and `Analyst.prompt` skip echoes for You.
- The app dims echoed rows in the transcript and shows the note above your feedback.

## Key decisions

- **Discount, don't just warn** (Tom's call): feedback on other people's words is worse than less feedback.
- **The echo is worked out from the meeting, not saved with the feedback**, so the saved format stays the same.
  Feedback saved before this change also shows the note when the meeting has echoes.
- **Your longer line that only starts with Them's words is kept**: on real meetings those are your own replies
  ("Yeah." then "Yeah. I want to get to a point where…").

## Manual checks

- M1: open the heavy-echo meeting and analyse You: echoed lines are dimmed and a quiet line says how many were left
  out. A clean meeting shows neither.

## Spec

`CandraCore/Tests/CandraSpecs/DiscountRoomEchoesSpecs.swift`.

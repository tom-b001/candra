# Candra: architecture overview

## What it is

A native macOS app that turns your Hex meeting transcripts into coaching. The MVP judges how
you showed up against Kim Scott's Radical Candor framework. Later analyses (summaries, actions,
follow-ups) plug into the same meeting library. One user (you), one Mac, everything local.

## Main parts

```
 ~/Documents/Hex Meetings/*.md          ~/.config/agents/bin/agentcmd opus
            │ (read-only)                          │ (prompt in, JSON out)
            ▼                                      ▼
   ┌──────────────┐   meetings   ┌──────────────────────────┐
   │   Library    │────────────▶│        Analyst           │
   │ finds/parses │              │ candor prompt → Feedback │
   └──────────────┘              └────────────┬─────────────┘
            │                                 │ save / load
            ▼                                 ▼
   ┌───────────────────────────────────────────────────────┐
   │ Feedback store  ~/Library/Application Support/Candra/ │
   └───────────────────────────────────────────────────────┘
            ▲
            │  CandraCore (Swift package, no UI)
   ─────────┼──────────────────────────────────────────────
            │
   ┌──────────────┐
   │  Mac app     │  SwiftUI: meeting list → meeting → "Analyse" → feedback
   └──────────────┘
```

- **Library**: lists the transcripts in the Hex folder and parses each into a meeting (title,
  date, duration, turns tagged `You` / `Them` with timestamps). Never writes to the folder.
- **Analyst**: builds the Radical Candor prompt from a meeting, runs the machine's agent CLI and
  turns its JSON answer into feedback. An analysis is one kind; later kinds (summary, actions)
  sit beside it.
- **Feedback store**: one JSON file per analysed meeting in Application Support, keyed by
  the transcript's file name.
- **Mac app**: a thin SwiftUI shell over `CandraCore`.

## Main flow

1. Open Candra. It lists the meetings in the Hex folder, newest first, marking those already
   analysed.
2. Pick one. Its transcript shows, with its saved feedback if it has any.
3. Press **Analyse**. The Analyst runs (a minute or two, with progress shown), then the feedback
   is saved and shown. It has two levels:
   - **Overall:** your quadrant for the meeting and how reliable this meeting is to judge.
   - **Moments:** each notable thing you said, plotted as dots on the 2×2. Each moment has
     the quote and timestamp, its quadrant, why it landed there and a Radical Candor rewrite.
     Clicking a moment jumps to that line in the transcript.

   2–3 tips follow, drawn from the patterns across moments.

## Key choices

- **SwiftUI with a separate `CandraCore` package.** The app is native, and an iOS app can
  reuse the core later.
- **A Swift package rather than an Xcode project.** `swift build` / `swift test` run from the
  command line, and a small script wraps the result into `Candra.app`. Agents and CI can build
  it without opening Xcode.
- **The markdown files are the database for meetings.** Hex already keeps them, so there's
  nothing to sync. Candra's own data is only the saved feedback, as plain JSON files. There's
  no database until trends need one.
- **AI goes through `agentcmd opus`,** the same mechanism as team-health. The model follows
  `~/.config/agents/local.json`, and Candra holds no keys. The cost of this choice is that the
  app is not sandboxed, so it's a personal build rather than an App Store app.
- **The AI judges meeting type and how reliable a meeting is to judge.** You don't tag
  anything. A large hybrid meeting or an in-person 1:1 with no `Them` lines gets a low
  reliability, not a confident verdict.
- **No score.** The result is a quadrant plus evidence. A number would look more precise than
  the analysis really is.

## Constraints

Read-only on the Hex folder. One user, local only, macOS 14+. Nothing leaves the Mac except the
prompt sent through the agent CLI, and that's only sent when you press Analyse. Nothing
runs automatically in the background.

## Acceptance approach

- Specs use Swift Testing in `CandraCore`'s test target, in-process. A driver calls the core's
  top-level operations (list meetings, open one, analyse it) the way the app does.
- The actor is **you**. The world consists of a temp Hex folder of fixture transcripts and a fake
  `agentcmd` that returns canned feedback, so the specs never call a real model.
- **Contract (`contract/`):**
  - The Hex transcript format, which Candra consumes.
  - The feedback JSON schema that the AI must return, which the fake's answers are validated
    against.
- The UI isn't driven in the MVP. Slice 1's harness task sets this up and adds one smoke spec.

## Left open

- The UI for trends over time
- Summaries and actions
- iOS
- Whether Hex's speaker labels can name the people in "Them"
- Running analyses automatically when a new transcript appears

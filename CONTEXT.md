# Glossary

- **Hex**: the app that records meetings and saves their transcripts.
- **Hex folder**: where Hex saves transcripts, `~/Documents/Hex Meetings/` unless another is chosen in Settings (kept under `HexFolder`).
- **Transcript**: a markdown file Hex writes to the Hex folder. It's read-only for Candra.
- **Meeting**: a parsed transcript, with a title, date, duration and turns.
- **Turn**: one block of speech: a speaker (`You` or `Them`), a timestamp and the text.
- **You / Them**: Hex's speaker labels. You is your microphone. Them is everyone else, merged.
- **Echo**: one of your turns that closely repeats the Them turn just before it, because your mic picked up the room. Analysing You leaves echoes out (the prompt, the times a moment may use) and says how many; the transcript hides them until you press Show, then shows them dimmed. See `docs/features/discount-room-echoes.md`.
- **Analysis**: running one kind of AI review on a meeting. In the MVP the only kind is candor.
- **Feedback**: the result of a candor analysis: a headline, a summary, moments, tips and reliability; the verdict comes from its moments.
- **Subject**: who an analysis coaches: You (the default) or Them, treated as one person and written about as they/them/their. Each subject's feedback is saved and kept apart per meeting; only You's feeds the meeting list's mark.
- **Analysis session**: each meeting's analysis state, per subject, (idle, running, result or error) while Candra is open. A meeting starts from its saved feedback, and a successful run is saved.
- **Feedback store**: one JSON file per transcript and subject (`<transcript file name>.json` for You, `.them.json` for Them) in `~/Library/Application Support/Candra/`. An unreadable file counts as not analysed. Dismissed moments sit in a file beside it (`….dismissed.json`).
- **Meeting name**: a name you gave a meeting in Candra (right-click, Rename…). Kept in `titles.json` in Candra's own folder, by transcript file name (`TitleStore`); shown wherever the title shows and in the prompt's "Meeting:" line. The Hex file is never touched. See `docs/features/rename-a-meeting.md`.
- **AI command**: what Candra runs to ask the AI. A custom one chosen in Settings (kept under `AgentCommand`), else automatic: `~/.config/agents/bin/agentcmd`, then `claude`, `opencode`, `pi` (searching the `PATH` and the mise shims). Commands running `claude` or `pi` get the prompt on stdin; others get it as the last argument.
- **Quadrant**: one of Radical Candor, Ruinous Empathy, Obnoxious Aggression or Manipulative
  Insincerity. It comes from two axes, Care Personally and Challenge Directly.
- **Verdict / overall**: the meeting's quadrant as a whole, worked out by Candra from the moments (the quadrant with
  the most; a tie goes to where their mean care and challenge fall, exactly 0.5 counting as low, then to the 2×2's
  order), never taken from the AI. See `docs/features/verdict-from-the-moments.md`.
- **Headline**: the AI's one short line naming this meeting's pattern, shown over the summary. Feedback saved before
  headlines shows the verdict's standard sentence instead ("You cared, but held back the challenge.").
- **Breakdown**: the quiet line under the headline counting the moments per quadrant, most first, e.g.
  "3 Ruinous Empathy · 2 Radical Candor".
- **Moment**: one notable thing You said. It has a quote, a timestamp, its quadrant, why it
  landed there and, where it helps, a pointer. It also has care and challenge (0 to 1), which only
  place its dot on the 2×2 and are never shown; its quadrant must agree with them.
- **2×2 / plot**: the Radical Candor quadrant chart. The verdict is emphasised and each moment is a numbered dot placed by its challenge (across) and care (up). Picking a dot selects the same thing as picking its moment.
- **Dismissed moment**: a moment you judged invalid (e.g. it quotes a garbled line). It leaves the list and the 2×2
  and doesn't count towards the verdict or breakdown until restored; Analyse again clears dismissals. See
  `docs/features/dismiss-a-moment.md`.
- **Pointer**: a short hint on what to do instead at that moment. Left out when there is
  nothing useful to say, e.g. a moment that went well.
- **Tip**: one concrete thing to try next time.
- **Reliability**: how far this meeting can be judged, given its type and how clear the speaker
  labels are. For example, a stand-up gives little signal, and an in-person meeting has no `Them` lines.
- **Coaching principles**: the rules the candor analysis follows to stay truthful and calibrated.
  See `docs/coaching-principles.md`.
- **Meeting type**: the AI's guess, e.g. 1:1, stand-up or large hybrid.

## Spec words (`CandraCore/Tests/CandraDSL`)

- `hex.hasNoMeetings()`: the Hex folder exists and is empty.
- `you.openCandra()`: open the app.
- `you.seeNoMeetings()`: the meeting list is empty.
- `hex.hasMeeting(on:at:lasting:titled:saying:)`: Hex has saved a transcript; `on` is a weekday of one fixed week, `at` is `HH:mm`; `saying` is the turns it saved, as `.you("Morning", at: "00:11")` / `.them(...)` (none: a short default exchange; `[]`: no turns).
- `hex.hasOtherFile(named:)`: a file that isn't a Hex transcript.
- `hex.folderIsMissing()`: there's no Hex folder.
- `hex.savesMeeting(on:at:)`: Hex saves a transcript while Candra is open.
- `you.seeMeetings(_:)`: the listed meetings, in order, as `Thursday 15:00`.
- `you.seeMeeting(on:at:lasting:titled:)`: one meeting's details as shown.
- `you.seeMeetingMarkedAnalysed(on:at:as:)` / `you.seeMeetingNotMarked(on:at:)`: the list marks that meeting with its verdict / has no mark on it.
- `you.areToldHexFolderIsMissing()`: the message says the Hex folder is missing and names the path.
- `you.renamesMeeting(on:at:to:)` / `you.resetsMeetingName(on:at:)`: give the listed meeting a name of your own (blank resets it) / choose "Reset to Hex name".
- `agent.wasToldTheMeetingIsTitled(_:)`: the prompt's "Meeting:" line has that title.
- `hex.seeTranscriptsUntouched()`: the Hex folder holds exactly the files Hex saved, unchanged.
- `you.opensMeeting(on:at:)`: pick that meeting in the list.
- `you.seeOpenMeeting(on:at:lasting:titled:)`: the opened meeting's header as shown.
- `you.seeTranscript(_:)`: the opened meeting's turns, in order, as shown.
- `you.seeNothingWasSaid()`: the opened meeting says nothing was said.
- `worldWithAgent()`: like `world()`, plus `agent`, the AI Candra asks for feedback (never a real model).
- `agent.willAnswer(overall:reliability:meetingType:headline:moments:tips:)`: the AI returns a valid answer (with a made-up score added, as models do); `overall` is the AI's own quadrant, which Candra ignores; `headline` has a default; moments as `.moment(at:quote:quadrant:why:pointer:care:challenge:)` (`care`/`challenge` default to the middle of the quadrant); `inACodeFence: true` wraps it in a markdown code fence.
- `agent.willAnswerWithoutAxes(onMomentAt:)` / `agent.willAnswerWithAxes(care:challenge:onMomentAt:)`: the last scripted answer, except that moment has no care/challenge / has those values (out of range, or on the wrong side of its quadrant).
- `agent.willAnswerWith(_:)`: the AI returns this raw text.
- `agent.willAnswerWithoutAHeadline()`: the last scripted answer, without its headline.
- `you.seeHeadline(_:)`: the line over the feedback (the AI's headline, or the verdict's standard sentence).
- `you.seeBreakdown(_:)`: the breakdown under the headline, in order, as `.moments(3, in: .ruinousEmpathy)`.
- `you.feedbackWasSavedBeforeHeadlines(forMeetingOn:at:withOverall:)`: that meeting's saved feedback is rewritten as an older Candra saved it: the AI's overall quadrant and no headline.
- `agent.willFail(saying:)`: the agent command exits with an error.
- `agent.wasToldMomentsMayOnlyBeAt(_:)`: the prompt lists exactly those times as the only ones a moment may use.
- `agent.wasNotCalled()` / `agent.wasCalledTimes(_:)`: how often the AI ran.
- `you.quitsAndReopensCandra()`: quit and open Candra again on the same Hex folder; what it saved stays, what it only held in memory is gone.
- `you.seeSavedFeedbackFile(forMeetingOn:at:)` / `you.seeNoSavedFeedbackFile(forMeetingOn:at:)`: Candra has / hasn't saved feedback for that meeting in its own folder.
- `you.savedFeedbackIsDamaged(forMeetingOn:at:)`: that meeting's saved feedback can't be read.
- `you.feedbackCannotBeSaved()`: Candra's own folder can't be written to.
- `you.areToldFeedbackWasNotSaved()`: the message says the feedback couldn't be saved.
- `hex.removesMeeting(on:at:)`: the transcript is deleted from the Hex folder.
- `agent.wasGivenTheMeeting(saying:)`: the prompt had those turns.
- `agent.wasNotGiven(_:)`: the prompt had none of those turns.
- `agent.wasToldEchoesWereLeftOut(_:)` / `agent.wasToldNoEchoesWereLeftOut()`: the prompt says how many of your lines were left out as echoes / says nothing about it.
- `you.areToldEchoesWereLeftOut(_:)` / `you.areToldNoEchoesWereLeftOut()`: the quiet line above your feedback says how many of your lines were left out as echoes / there is no such line.
- `you.seeTranscriptLinesDimmed(_:)` / `you.seeNoTranscriptLinesDimmed()`: the transcript shows exactly the lines at those times dimmed (echoes) / none.
- `you.areToldEchoedLinesAreHidden(_:)` / `you.areToldEchoedLinesAreShown(_:)` / `you.areToldNothingAboutEchoedLines()`: the quiet line at the top of the transcript says that many echoed lines are hidden (offers Show) / shown (offers Hide) / there is no such line.
- `you.showsEchoedLines()` / `you.hidesEchoedLines()`: you press Show / Hide on that line; the choice is for every meeting and kept.
- `you.clicksTimestamp(_:)`: you click a timestamp link ("00:12") in the feedback's text.
- `you.seePlot(overall:dots:)`: the 2×2 emphasises that quadrant (the verdict) and has one dot per moment, in order, as `.dot(at:quadrant:)`.
- `you.seeMoment(at:placedFurtherRightThanMomentAt:)`: the first moment's dot sits further right than the second's.
- `you.clicksDot(forMomentAt:)`: click that moment's dot.
- `you.dismissesMoment(at:)` / `you.restoresMoment(at:)`: dismiss the moment at that time / show the dismissed moments and restore it.
- `you.areToldMomentsWereDismissed(_:)` / `you.areToldNoMomentsWereDismissed()`: the Moments heading says how many are dismissed / says nothing about it.
- `you.areToldNothingIsLeftToJudge()`: with every moment dismissed, the feedback says there's nothing left to judge and suggests Analyse again, with no 2×2.
- `you.seeTranscriptLineShown(at:)` / `you.seeMomentMarked(at:)`: the transcript is scrolled to that line / the moment is marked in the list.
- `you.analyseTheMeeting()`: press Analyse on the opened meeting.
- `you.seeOverall(_:reliability:meetingType:)`: the overall result as shown (the verdict, reliability and meeting type).
- `you.seeMoments(_:)`: the moments, in order, as `.moment(at:quote:quadrant:)`.
- `you.seeMoment(at:withPointer:)` / `you.seeNoPointer(onMomentAt:)`: the moment at that time shows that pointer / none.
- `you.seeTips(_:)`: how many tips.
- `you.seeNoScore()`: no number is shown for the verdict.
- `you.seeNoFeedback()`: no feedback is shown.
- `you.areToldNothingOfYoursToAnalyse()`: the message says so.
- `you.switchesToYou()` / `you.switchesToThem()`: switch the open meeting's subject to You or Them (opening a meeting starts on You).
- `you.analyseThem()`: analyse Them.
- `you.areToldNothingOfTheirsToAnalyse()`: the message says so.
- `you.seeOverall(_:)`: only the verdict as shown.
- `you.areToldAnalysisFailed(mentioning:)`: the message says it failed and names the agent's error.
- `you.areToldAnswerWasRejected(mentioning:)`: the message says the answer couldn't be used (and, if given, what was wrong).
- `otherHex()`: another Hex folder, with the same `hasMeeting`, `hasNoMeetings`, `savesMeeting` words as `hex`.
- `hex.removesTheFolder()`: the folder is deleted.
- `hex.movesTheFolderToTheTrash()`: the folder is moved to the Trash (a rename); it is gone from its path.
- `you.choosesTheHexFolder(of:)`: pick that folder in Settings.
- `you.usesTheDefaultHexFolder()`: press "Use default".
- `you.quitsAndReopensCandra()`: quit and open again; settings stay.
- `you.areToldHexFolderIsMissing(at:)`: the message says the Hex folder is missing and names that folder's path.
- `you.areToldHexFolderGoesMissing(at:)`: within a few seconds, the same message, for a folder deleted while Candra is open.
- `you.areToldNothingAboutTheHexFolder()`: within a few seconds, no message about the Hex folder (the missing message has gone).
- `you.seeNoMeetingOpen()`: no meeting is open.
- `machine.hasNoAgents()`: neither `agentcmd` nor `claude`, `opencode` or `pi` is installed.
- `machine.hasAgent(_:)` / `machine.hasAgentInMiseShims(_:)`: that CLI is installed on the `PATH` / only as a mise shim.
- `machine.hasAgentCmd(running:)`: `agentcmd` is installed and gives a command with that name.
- `you.setsTheAICommand(to:)` / `you.usesTheAutomaticAICommand()`: a custom AI command is typed in Settings (blank clears it) / "Use automatic" is pressed.
- `agent.wasInvokedAs(_:receivingPromptOnStdin:)`: the last run's command name and flags, and whether the prompt came on stdin (else as the last argument).
- `you.areToldNoAgentWasFound()`: the message names claude, opencode and pi and points to Settings.

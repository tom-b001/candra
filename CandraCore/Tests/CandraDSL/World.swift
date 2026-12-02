import CandraCore
import CandraDriver
import Foundation
import Testing

/// The four quadrants, for specs that pass one between their own steps.
public typealias Quadrant = CandraCore.Quadrant

/// The world a spec runs in: Hex's folder of transcripts, and you, using Candra.
public func world() -> (Hex, You) {
    let hex = Hex()
    return (hex, You(hex: hex))
}

/// The same world, with the AI that Candra asks for feedback.
public func worldWithAgent() -> (Hex, You, Agent) {
    let agent = Agent()
    let hex = Hex()
    return (hex, You(hex: hex, agent: agent), agent)
}

/// The same world, on a machine with its own set of agents installed (none to begin with).
public func worldWithMachine() -> (Hex, You, Agent, Machine) {
    let agent = Agent()
    let hex = Hex()
    let machine = Machine(agent: agent)
    return (hex, You(hex: hex, agent: agent, machine: machine), agent, machine)
}

/// Another Hex folder, apart from the usual one.
public func otherHex() -> Hex { Hex() }

/// Hex, the app that records meetings and saves their transcripts.
public final class Hex: @unchecked Sendable {
    let folder = HexFolder()
    private var fileNames: [String: String] = [:]
    private var savedTexts: [String: String] = [:]

    public func hasNoMeetings(sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            try folder.create()
        } catch {
            Issue.record("Couldn't make an empty Hex folder: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// Hex has saved a transcript. `on` is a weekday of one fixed week; `at` is "HH:mm".
    public func hasMeeting(
        on day: String,
        at time: String,
        lasting duration: String = "30:00",
        titled title: String = "Meeting",
        saying turns: [SaidTurn]? = nil,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do {
            let name = try folder.saveTranscript(
                date: try Week.date(on: day, at: time), duration: duration, title: title, turns: turns)
            fileNames["\(day) \(time)"] = name
            savedTexts[name] = try folder.text(of: name)
        } catch {
            Issue.record("Couldn't save a Hex transcript: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// Hex has saved a transcript where you speak once a minute, `lines` times, from 01:00.
    public func hasMeeting(
        on day: String, at time: String, withYouSpeakingEveryMinute lines: Int,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        hasMeeting(
            on: day, at: time, saying: (1...lines).map { .you("Line \($0)", at: String(format: "%02d:00", $0)) },
            sourceLocation: sourceLocation)
    }

    /// The transcript is deleted from the Hex folder.
    public func removesMeeting(
        on day: String, at time: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do {
            try folder.removeTranscript(named: try fileName(on: day, at: time))
        } catch {
            Issue.record("Couldn't remove the Hex transcript: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// The transcript file, and the folder's files, are exactly as Hex saved them.
    public func seeTranscriptsUntouched(sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            let files = try folder.fileNames()
            if files != savedTexts.keys.sorted() {
                Issue.record(
                    "You see the Hex folder holding \(files), expected only what Hex saved", sourceLocation: sourceLocation)
            }
            for (name, text) in savedTexts where try folder.text(of: name) != text {
                Issue.record("You see \(name) changed since Hex saved it", sourceLocation: sourceLocation)
            }
        } catch {
            Issue.record("Couldn't read the Hex folder: \(error)", sourceLocation: sourceLocation)
        }
    }

    func fileName(on day: String, at time: String) throws -> String {
        guard let name = fileNames["\(day) \(time)"] else { throw NoSuchMeeting(day: day, time: time) }
        return name
    }

    /// A file in the Hex folder that isn't a Hex transcript.
    public func hasOtherFile(named name: String, sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            try folder.saveFile(named: name, text: Self.notes(forFileNamed: name))
        } catch {
            Issue.record("Couldn't save \(name): \(error)", sourceLocation: sourceLocation)
        }
    }

    /// Markdown notes have no Hex header; any other file type holds a valid transcript, so only
    /// its type keeps it out of the list.
    private static func notes(forFileNamed name: String) -> String {
        name.hasSuffix(".md")
            ? "# Notes\n\nJust some notes.\n"
            : "# Meeting\n\n- **Date:** Monday, November 23, 2026, 8:00 AM\n- **Duration:** 10:00\n"
    }

    /// The folder is deleted.
    public func removesTheFolder(sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            try folder.remove()
        } catch {
            Issue.record("Couldn't delete the Hex folder: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// The folder is moved to the Trash (a rename, so it is gone from its path).
    public func movesTheFolderToTheTrash(sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            try folder.moveAway()
        } catch {
            Issue.record("Couldn't move the Hex folder to the Trash: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// Nothing creates the folder until Hex saves into it, so there's nothing to do.
    public func folderIsMissing() {}

    /// Hex saves a transcript while Candra is open.
    public func savesMeeting(
        on day: String, at time: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        hasMeeting(on: day, at: time, sourceLocation: sourceLocation)
    }
}

/// You, the person using Candra.
public final class You: @unchecked Sendable {
    private let hex: Hex
    private var candra: CandraApp?
    private let agent: Agent?
    private let machine: Machine?
    private let settings = InMemorySettings()
    private let feedbackFolder = FeedbackFolder()

    init(hex: Hex, agent: Agent? = nil, machine: Machine? = nil) {
        self.hex = hex
        self.agent = agent
        self.machine = machine
    }

    public func openCandra() async throws {
        let app = CandraApp(hexFolder: hex.folder.url, settings: settings, feedbackFolder: feedbackFolder.url)
        try await app.open()
        candra = app
    }

    /// You pick that folder in Settings.
    public func choosesTheHexFolder(of other: Hex, sourceLocation: SourceLocation = #_sourceLocation) async {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        candra.chooseHexFolder(other.folder.url)
    }

    /// You switch the opened meeting to your own feedback.
    public func switchesToYou(sourceLocation: SourceLocation = #_sourceLocation) {
        switchTo(.you, sourceLocation: sourceLocation)
    }

    /// You switch the opened meeting to Them's feedback.
    public func switchesToThem(sourceLocation: SourceLocation = #_sourceLocation) {
        switchTo(.them, sourceLocation: sourceLocation)
    }

    private func switchTo(_ subject: AnalysisSubject, sourceLocation: SourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        candra.switchTo(subject)
    }

    /// You analyse Them in the opened meeting.
    public func analyseThem(sourceLocation: SourceLocation = #_sourceLocation) async {
        switchTo(.them, sourceLocation: sourceLocation)
        await analyseTheMeeting(sourceLocation: sourceLocation)
    }

    /// The message says there is nothing of theirs to analyse.
    public func areToldNothingOfTheirsToAnalyse(sourceLocation: SourceLocation = #_sourceLocation) {
        let message = candra?.analysisMessage ?? ""
        if !message.contains("nothing of theirs to analyse") {
            Issue.record(
                "You were told \(message.isEmpty ? "nothing" : message), expected there is nothing of theirs to analyse",
                sourceLocation: sourceLocation)
        }
    }

    /// The overall quadrant as shown.
    public func seeOverall(_ quadrant: Quadrant, sourceLocation: SourceLocation = #_sourceLocation) {
        guard let feedback = candra?.feedback else {
            Issue.record(
                "You see no feedback (\(candra?.analysisMessage ?? "no message"))", sourceLocation: sourceLocation)
            return
        }
        if feedback.verdict != quadrant {
            Issue.record("You see \(feedback.verdict) overall, expected \(quadrant)", sourceLocation: sourceLocation)
        }
    }

    /// The headline over the feedback: the AI's line for this meeting, or the standard sentence for the verdict.
    public func seeHeadline(_ expected: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let shown = candra?.shownHeadline
        if shown != expected {
            Issue.record(
                "You see the headline \(shown.map { "\"\($0)\"" } ?? "nowhere"), expected \"\(expected)\"",
                sourceLocation: sourceLocation)
        }
    }

    /// The breakdown under the headline: how many moments fell in each quadrant, in the order shown.
    public func seeBreakdown(_ expected: [ShownCount], sourceLocation: SourceLocation = #_sourceLocation) {
        let shown = candra?.shownBreakdown ?? []
        if shown != expected {
            Issue.record("You see the breakdown \(shown), expected \(expected)", sourceLocation: sourceLocation)
        }
    }

    /// The saved feedback for that meeting is rewritten as Candra saved it before headlines: the AI's overall quadrant
    /// and no headline.
    public func feedbackWasSavedBeforeHeadlines(
        forMeetingOn day: String, at time: String, withOverall overall: Quadrant,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do {
            if try !feedbackFolder.rewriteSavedFileAsBeforeHeadlines(
                forTranscript: try hex.fileName(on: day, at: time), overall: overall.rawValue)
            {
                Issue.record("There is no saved feedback for \(day) \(time) to rewrite", sourceLocation: sourceLocation)
            }
        } catch {
            Issue.record("Couldn't rewrite the saved feedback: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// You press "Use default" in Settings.
    public func usesTheDefaultHexFolder(sourceLocation: SourceLocation = #_sourceLocation) async {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        candra.useDefaultHexFolder()
    }

    /// No meeting is open.
    public func seeNoMeetingOpen(sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        if let opened = candra.opened {
            Issue.record("You see \(opened) open, expected no meeting", sourceLocation: sourceLocation)
        }
    }

    /// You quit Candra and open it again on the same Hex folder. What it saved stays; what it only held in memory is gone.
    public func quitsAndReopensCandra() async throws {
        try await openCandra()
    }

    /// Candra has saved feedback for that meeting, in its own folder.
    public func seeSavedFeedbackFile(
        forMeetingOn day: String, at time: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        if savedFile(on: day, at: time, sourceLocation: sourceLocation) == nil {
            Issue.record("You see no saved feedback for \(day) \(time)", sourceLocation: sourceLocation)
        }
    }

    /// Candra has not saved feedback for that meeting.
    public func seeNoSavedFeedbackFile(
        forMeetingOn day: String, at time: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        if savedFile(on: day, at: time, sourceLocation: sourceLocation) != nil {
            Issue.record("You see saved feedback for \(day) \(time), expected none", sourceLocation: sourceLocation)
        }
    }

    private func savedFile(on day: String, at time: String, sourceLocation: SourceLocation) -> URL? {
        do {
            return feedbackFolder.savedFile(forTranscript: try hex.fileName(on: day, at: time))
        } catch {
            Issue.record("There is no such meeting: \(error)", sourceLocation: sourceLocation)
            return nil
        }
    }

    /// The saved feedback for that meeting can't be read.
    public func savedFeedbackIsDamaged(
        forMeetingOn day: String, at time: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do {
            if try !feedbackFolder.damageSavedFile(forTranscript: try hex.fileName(on: day, at: time)) {
                Issue.record("There is no saved feedback for \(day) \(time) to damage", sourceLocation: sourceLocation)
            }
        } catch {
            Issue.record("Couldn't damage the saved feedback: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// Candra's own folder can't be written to.
    public func feedbackCannotBeSaved(sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            try feedbackFolder.makeUnwritable()
        } catch {
            Issue.record("Couldn't block Candra's folder: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// The message says the feedback couldn't be saved.
    public func areToldFeedbackWasNotSaved(sourceLocation: SourceLocation = #_sourceLocation) {
        let message = candra?.saveMessage ?? ""
        if !message.contains("couldn't be saved") {
            Issue.record(
                "You were told \(message.isEmpty ? "nothing" : message), expected the feedback couldn't be saved",
                sourceLocation: sourceLocation)
        }
    }

    /// You press Analyse on the opened meeting.
    public func analyseTheMeeting(sourceLocation: SourceLocation = #_sourceLocation) async {
        guard let candra, let agent else {
            Issue.record("You haven't opened Candra, or there's no AI in this world", sourceLocation: sourceLocation)
            return
        }
        if let machine {
            await candra.analyse(on: machine.environment)
        } else {
            await candra.analyse(using: agent.command)
        }
    }

    /// You type a custom AI command in Settings.
    public func setsTheAICommand(to command: String, sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        candra.setAICommand(command)
    }

    /// You press "Use automatic" in Settings.
    public func usesTheAutomaticAICommand(sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        candra.useAutomaticAICommand()
    }

    /// The message says no AI agent was found, names claude, opencode and pi, and points to Settings.
    public func areToldNoAgentWasFound(sourceLocation: SourceLocation = #_sourceLocation) {
        let message = candra?.analysisMessage ?? ""
        let words = Set(message.split(whereSeparator: { !$0.isLetter }).map(String.init))
        let missing = ["claude", "opencode", "pi", "Settings"].filter { !words.contains($0) }
        if message.isEmpty || !missing.isEmpty {
            Issue.record(
                "You were told \(message.isEmpty ? "nothing" : message), expected no AI agent was found, naming claude, opencode and pi and pointing to Settings",
                sourceLocation: sourceLocation)
        }
    }

    /// The overall result as shown.
    public func seeOverall(
        _ quadrant: Quadrant, reliability: ReliabilityLevel, meetingType: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let feedback = candra?.feedback else {
            Issue.record(
                "You see no feedback (\(candra?.analysisMessage ?? "no message"))", sourceLocation: sourceLocation)
            return
        }
        if feedback.verdict != quadrant {
            Issue.record("You see \(feedback.verdict) overall, expected \(quadrant)", sourceLocation: sourceLocation)
        }
        if feedback.reliability.level != reliability {
            Issue.record(
                "You see \(feedback.reliability.level) reliability, expected \(reliability)",
                sourceLocation: sourceLocation)
        }
        if feedback.meetingType != meetingType {
            Issue.record(
                "You see a \(feedback.meetingType) meeting, expected \(meetingType)", sourceLocation: sourceLocation)
        }
    }

    /// The moments, in order.
    public func seeMoments(_ expected: [ShownMoment], sourceLocation: SourceLocation = #_sourceLocation) {
        let shown = candra?.shownMoments ?? []
        if shown != expected {
            Issue.record("You see moments \(shown), expected \(expected)", sourceLocation: sourceLocation)
        }
    }

    private static func describe(_ shown: String??) -> String {
        guard let moment = shown else { return "no moment" }
        guard let pointer = moment else { return "a moment with no pointer" }
        return "pointer \"\(pointer)\""
    }

    /// The moment at this time shows this pointer.
    public func seeMoment(at timestamp: String, withPointer expected: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let shown = candra?.shownPointer(at: timestamp)
        if shown != .some(expected) {
            Issue.record(
                "You see \(Self.describe(shown)) on the moment at \(timestamp), expected pointer \"\(expected)\"",
                sourceLocation: sourceLocation)
        }
    }

    /// The moment at this time shows no pointer.
    public func seeNoPointer(onMomentAt timestamp: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let shown = candra?.shownPointer(at: timestamp)
        if shown != .some(nil) {
            Issue.record(
                "You see \(Self.describe(shown)) on the moment at \(timestamp), expected no pointer",
                sourceLocation: sourceLocation)
        }
    }

    public func seeTips(_ count: Int, sourceLocation: SourceLocation = #_sourceLocation) {
        let shown = candra?.feedback?.tips.count ?? 0
        if shown != count {
            Issue.record("You see \(shown) tips, expected \(count)", sourceLocation: sourceLocation)
        }
    }

    /// No number is shown for the verdict.
    public func seeNoScore(sourceLocation: SourceLocation = #_sourceLocation) {
        if candra?.feedback == nil {
            Issue.record("You see no feedback to check for a score", sourceLocation: sourceLocation)
        } else if candra?.feedbackShowsANumber == true {
            Issue.record("You see a score in the feedback", sourceLocation: sourceLocation)
        }
    }

    /// The 2×2 emphasises the overall quadrant and has one dot per moment, in order, each in its quadrant.
    public func seePlot(
        overall: Quadrant, dots: [ShownDot], sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let plot = candra?.plot else {
            Issue.record("You see no 2×2", sourceLocation: sourceLocation)
            return
        }
        if plot.overall != overall {
            Issue.record("You see \(plot.overall) emphasised, expected \(overall)", sourceLocation: sourceLocation)
        }
        if plot.dots != dots {
            Issue.record("You see dots \(plot.dots), expected \(dots)", sourceLocation: sourceLocation)
        }
    }

    /// The first moment's dot sits further right than the second's.
    public func seeMoment(
        at timestamp: String, placedFurtherRightThanMomentAt other: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let across = candra?.dotAcross(at: timestamp), let otherAcross = candra?.dotAcross(at: other) else {
            Issue.record("You see no dot for \(timestamp) or \(other)", sourceLocation: sourceLocation)
            return
        }
        if across <= otherAcross {
            Issue.record("The dot at \(timestamp) doesn't sit further right than the one at \(other)", sourceLocation: sourceLocation)
        }
    }

    /// You click the dot of the moment at this time.
    public func clicksDot(forMomentAt timestamp: String, sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        candra.clickDot(at: timestamp)
    }

    /// The transcript shows the line at this time as the one scrolled to.
    public func seeTranscriptLineShown(at timestamp: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let shown = candra?.shownTranscriptLine
        if shown != timestamp {
            Issue.record(
                "You see \(shown ?? "no line") shown in the transcript, expected \(timestamp)",
                sourceLocation: sourceLocation)
        }
    }

    /// The moment at this time is marked in the list.
    public func seeMomentMarked(at timestamp: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let marked = candra?.markedMoment
        if marked != timestamp {
            Issue.record(
                "You see \(marked ?? "no moment") marked, expected \(timestamp)", sourceLocation: sourceLocation)
        }
    }

    /// You dismiss the moment at this time as invalid.
    public func dismissesMoment(at timestamp: String, sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        if !candra.dismissMoment(at: timestamp) {
            Issue.record("You see no moment at \(timestamp) to dismiss", sourceLocation: sourceLocation)
        }
    }

    /// You show the dismissed moments and restore the one at this time.
    public func restoresMoment(at timestamp: String, sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        if !candra.restoreMoment(at: timestamp) {
            Issue.record("You see no dismissed moment at \(timestamp) to restore", sourceLocation: sourceLocation)
        }
    }

    /// The line under the moments says this many were dismissed and offers to show them.
    public func areToldMomentsWereDismissed(_ count: Int, sourceLocation: SourceLocation = #_sourceLocation) {
        let note = candra?.dismissedNote ?? ""
        let numbers = note.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        if numbers.first != count || !note.contains("dismissed") {
            Issue.record(
                "You were told \(note.isEmpty ? "nothing" : note), expected \(count) moments dismissed",
                sourceLocation: sourceLocation)
        }
    }

    /// No line says moments were dismissed.
    public func areToldNoMomentsWereDismissed(sourceLocation: SourceLocation = #_sourceLocation) {
        if candra?.feedback == nil {
            Issue.record("You see no feedback to check for dismissed moments", sourceLocation: sourceLocation)
        } else if let note = candra?.dismissedNote {
            Issue.record("You were told \(note), expected no moments dismissed", sourceLocation: sourceLocation)
        }
    }

    /// The feedback says there is nothing left to judge and suggests analysing again, with no verdict or 2×2.
    public func areToldNothingIsLeftToJudge(sourceLocation: SourceLocation = #_sourceLocation) {
        let message = candra?.nothingLeftMessage ?? ""
        if !message.contains("nothing left to judge") || !message.contains("Analyse again") {
            Issue.record(
                "You were told \(message.isEmpty ? "nothing" : message), expected nothing is left to judge and to analyse again",
                sourceLocation: sourceLocation)
        }
        if let plot = candra?.plot {
            Issue.record("You still see a 2×2: \(plot)", sourceLocation: sourceLocation)
        }
    }

    /// The quiet line above the feedback says this many of your lines were left out for repeating what someone else
    /// just said.
    public func areToldEchoesWereLeftOut(_ count: Int, sourceLocation: SourceLocation = #_sourceLocation) {
        let note = candra?.echoNote ?? ""
        let numbers = note.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        if numbers.first != count || !note.contains("Left out") {
            Issue.record(
                "You were told \(note.isEmpty ? "nothing" : note), expected \(count) of your lines were left out",
                sourceLocation: sourceLocation)
        }
    }

    /// No line above the feedback says lines were left out.
    public func areToldNoEchoesWereLeftOut(sourceLocation: SourceLocation = #_sourceLocation) {
        if candra?.feedback == nil {
            Issue.record("You see no feedback to check for lines left out", sourceLocation: sourceLocation)
        } else if let note = candra?.echoNote {
            Issue.record("You were told \(note), expected nothing left out", sourceLocation: sourceLocation)
        }
    }

    /// The transcript dims exactly the lines at these times (and still shows them).
    public func seeTranscriptLinesDimmed(_ timestamps: [String], sourceLocation: SourceLocation = #_sourceLocation) {
        let dimmed = candra?.dimmedTranscriptLines ?? []
        if dimmed != timestamps {
            Issue.record("You see \(dimmed) dimmed, expected \(timestamps)", sourceLocation: sourceLocation)
        }
    }

    /// The transcript dims no line.
    public func seeNoTranscriptLinesDimmed(sourceLocation: SourceLocation = #_sourceLocation) {
        seeTranscriptLinesDimmed([], sourceLocation: sourceLocation)
    }

    /// The quiet line at the top of the transcript says this many echoed lines are hidden, and offers Show.
    public func areToldEchoedLinesAreHidden(_ count: Int, sourceLocation: SourceLocation = #_sourceLocation) {
        checkEchoBar(says: "\(count) echoed line\(count == 1 ? "" : "s") hidden", offers: "Show", sourceLocation: sourceLocation)
    }

    /// The quiet line at the top of the transcript says this many echoed lines are shown, and offers Hide.
    public func areToldEchoedLinesAreShown(_ count: Int, sourceLocation: SourceLocation = #_sourceLocation) {
        checkEchoBar(says: "\(count) echoed line\(count == 1 ? "" : "s") shown", offers: "Hide", sourceLocation: sourceLocation)
    }

    /// The transcript has no line about echoed lines.
    public func areToldNothingAboutEchoedLines(sourceLocation: SourceLocation = #_sourceLocation) {
        if let bar = candra?.echoBar {
            Issue.record("You were told \(bar.text) · \(bar.button), expected nothing", sourceLocation: sourceLocation)
        }
    }

    private func checkEchoBar(says text: String, offers button: String, sourceLocation: SourceLocation) {
        let bar = candra?.echoBar
        if bar?.text != text || bar?.button != button {
            Issue.record(
                "You were told \(bar.map { "\($0.text) · \($0.button)" } ?? "nothing"), expected \(text) · \(button)",
                sourceLocation: sourceLocation)
        }
    }

    /// You press Show on the line about echoed lines.
    public func showsEchoedLines(sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        candra.showEchoes(true)
    }

    /// You press Hide on the line about echoed lines.
    public func hidesEchoedLines(sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        candra.showEchoes(false)
    }

    /// You click the timestamp link ("00:12") in the feedback's text.
    public func clicksTimestamp(_ timestamp: String, sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        if !candra.clickTimestamp(timestamp) {
            Issue.record("You see no link to \(timestamp) in the feedback", sourceLocation: sourceLocation)
        }
    }

    public func seeNoFeedback(sourceLocation: SourceLocation = #_sourceLocation) {
        if let feedback = candra?.feedback {
            Issue.record("You see feedback: \(feedback)", sourceLocation: sourceLocation)
        }
    }

    public func areToldNothingOfYoursToAnalyse(sourceLocation: SourceLocation = #_sourceLocation) {
        let message = candra?.analysisMessage ?? ""
        if !message.contains("nothing of yours to analyse") {
            Issue.record(
                "You were told \(message.isEmpty ? "nothing" : message), expected there is nothing of yours to analyse",
                sourceLocation: sourceLocation)
        }
    }

    /// The error message says the analysis failed and names the agent's error.
    public func areToldAnalysisFailed(mentioning error: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let message = candra?.analysisMessage ?? ""
        if !message.contains("failed") || !message.contains(error) {
            Issue.record(
                "You were told \(message.isEmpty ? "nothing" : message), expected it failed, mentioning \(error)",
                sourceLocation: sourceLocation)
        }
    }

    /// The message says the answer couldn't be used, and, if given, names what was wrong.
    public func areToldAnswerWasRejected(
        mentioning reason: String? = nil, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let message = candra?.analysisMessage ?? ""
        if !message.contains("couldn't be used") || !message.contains(reason ?? "couldn't") {
            let wanted = reason.map { "the answer couldn't be used, mentioning \($0)" } ?? "the answer couldn't be used"
            Issue.record(
                "You were told \(message.isEmpty ? "nothing" : message), expected \(wanted)",
                sourceLocation: sourceLocation)
        }
    }

    public func seeNoMeetings(sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        if let message = candra.message {
            Issue.record("You were told: \(message)", sourceLocation: sourceLocation)
        }
        if !candra.listed.isEmpty {
            Issue.record(
                "You see meetings: \(candra.listedMeetings.joined(separator: ", "))",
                sourceLocation: sourceLocation
            )
        }
    }

    /// The listed meetings, in order, as "Thursday 15:00".
    public func seeMeetings(_ expected: [String], sourceLocation: SourceLocation = #_sourceLocation) async {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        let shown = { candra.listed.map { "\($0.day) \($0.time)" } }
        await candra.wait { shown() == expected }
        if shown() != expected {
            Issue.record(
                "You see \(shown()), expected \(expected)", sourceLocation: sourceLocation)
        }
    }

    /// One meeting's details as shown.
    public func seeMeeting(
        on day: String,
        at time: String,
        lasting duration: String,
        titled title: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        let expected = ListedMeeting(day: day, time: time, duration: duration, title: title)
        if !candra.listed.contains(expected) {
            Issue.record(
                "You see \(candra.listed), expected \(expected)", sourceLocation: sourceLocation)
        }
    }

    /// You rename the meeting in the list (right-click, Rename…). A blank name resets it to Hex's title.
    public func renamesMeeting(
        on day: String, at time: String, to title: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        do {
            try candra.renameMeeting(day: day, time: time, to: title)
        } catch {
            Issue.record("You couldn't rename the meeting: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// You choose "Reset to Hex name" on the meeting in the list.
    public func resetsMeetingName(
        on day: String, at time: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        do {
            try candra.resetMeetingName(day: day, time: time)
        } catch {
            Issue.record("You couldn't reset the meeting's name: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// You pick a meeting in the list.
    public func opensMeeting(
        on day: String, at time: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        do {
            try candra.openMeeting(day: day, time: time)
        } catch {
            Issue.record("You couldn't open the meeting: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// The list marks that meeting as analysed, with this overall quadrant.
    public func seeMeetingMarkedAnalysed(
        on day: String, at time: String, as quadrant: Quadrant, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let marked = marker(on: day, at: time, sourceLocation: sourceLocation)
        if marked != .some(quadrant) {
            Issue.record(
                "You see \(marked.flatMap { $0.map { "\($0)" } } ?? "no mark") on \(day) \(time), expected \(quadrant)",
                sourceLocation: sourceLocation)
        }
    }

    /// The list has no mark on that meeting.
    public func seeMeetingNotMarked(
        on day: String, at time: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        if let marked = marker(on: day, at: time, sourceLocation: sourceLocation), let quadrant = marked {
            Issue.record("You see \(quadrant) marked on \(day) \(time), expected no mark", sourceLocation: sourceLocation)
        }
    }

    /// The mark on the listed meeting: nil when Candra isn't open or the meeting isn't listed, .some(nil) when unmarked.
    private func marker(on day: String, at time: String, sourceLocation: SourceLocation) -> Quadrant?? {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return nil
        }
        do {
            return .some(try candra.markedQuadrant(day: day, time: time))
        } catch {
            Issue.record("You see no such meeting in the list: \(error)", sourceLocation: sourceLocation)
            return nil
        }
    }

    /// No two dots on the 2×2 overlap.
    public func seeNoDotsOverlapping(sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        guard candra.feedback != nil else {
            Issue.record("You see no 2×2 to check for overlapping dots", sourceLocation: sourceLocation)
            return
        }
        let overlapping = candra.overlappingDots
        if !overlapping.isEmpty {
            Issue.record("You see dots overlapping: \(overlapping)", sourceLocation: sourceLocation)
        }
    }

    /// Every dot on the 2×2 sits inside its moment's quadrant.
    public func seeEveryDotInItsQuadrant(sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        guard candra.feedback != nil else {
            Issue.record("You see no 2×2 to check the dots' quadrants on", sourceLocation: sourceLocation)
            return
        }
        let strays = candra.dotsOutsideTheirQuadrant
        if !strays.isEmpty {
            Issue.record("You see dots outside their quadrant: \(strays)", sourceLocation: sourceLocation)
        }
    }

    /// The opened meeting's header as shown.
    public func seeOpenMeeting(
        on day: String,
        at time: String,
        lasting duration: String,
        titled title: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let expected = ListedMeeting(day: day, time: time, duration: duration, title: title)
        if candra?.opened != expected {
            Issue.record(
                "You see \(String(describing: candra?.opened)), expected \(expected)",
                sourceLocation: sourceLocation)
        }
    }

    /// The opened meeting's turns, in order, as shown.
    public func seeTranscript(_ expected: [SaidTurn], sourceLocation: SourceLocation = #_sourceLocation) {
        let shown = candra?.transcript ?? []
        let expected = expected.map {
            ShownTurn(speaker: $0.speaker, timestamp: $0.timestamp, text: $0.text)
        }
        if shown != expected {
            Issue.record("You see \(shown), expected \(expected)", sourceLocation: sourceLocation)
        }
    }

    /// The opened meeting says nothing was said.
    public func seeNothingWasSaid(sourceLocation: SourceLocation = #_sourceLocation) {
        let message = candra?.emptyTranscriptMessage
        if message != "Nothing was said in this meeting" {
            Issue.record(
                "You were told \(message ?? "nothing"), expected nothing was said in this meeting",
                sourceLocation: sourceLocation)
        }
        if let turns = candra?.transcript, !turns.isEmpty {
            Issue.record("You see turns: \(turns)", sourceLocation: sourceLocation)
        }
    }

    public func areToldHexFolderIsMissing(sourceLocation: SourceLocation = #_sourceLocation) {
        areToldHexFolderIsMissing(at: hex, sourceLocation: sourceLocation)
    }

    /// Within a few seconds the message says the Hex folder is missing and names that folder's path.
    public func areToldHexFolderGoesMissing(at missing: Hex, sourceLocation: SourceLocation = #_sourceLocation) async {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        let path = missing.folder.url.path
        let told = { (candra.message ?? "").contains("Hex folder") && (candra.message ?? "").contains(path) }
        await candra.wait { told() }
        if !told() {
            Issue.record(
                "You were told \(candra.message ?? "nothing"), expected the Hex folder is missing at \(path)",
                sourceLocation: sourceLocation)
        }
    }

    /// Within a few seconds there is no message about the Hex folder.
    public func areToldNothingAboutTheHexFolder(sourceLocation: SourceLocation = #_sourceLocation) async {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        await candra.wait { candra.message == nil }
        if let message = candra.message {
            Issue.record("You were still told: \(message)", sourceLocation: sourceLocation)
        }
    }

    /// The message says the Hex folder is missing and names that folder's path.
    public func areToldHexFolderIsMissing(at missing: Hex, sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        let path = missing.folder.url.path
        let message = candra.message ?? ""
        if !message.contains("Hex folder") || !message.contains(path) {
            Issue.record(
                "You were told \(candra.message ?? "nothing"), expected the Hex folder is missing at \(path)",
                sourceLocation: sourceLocation
            )
        }
    }
}

struct NoSuchMeeting: Error { let day: String, time: String }

/// One fixed week (Monday 23 to Sunday 29 November 2026) that specs name days from.
enum Week {
    struct UnknownDay: Error { let name: String }

    static func date(on day: String, at time: String) throws -> Date {
        let days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
        guard let index = days.firstIndex(of: day) else { throw UnknownDay(name: day) }
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { throw UnknownDay(name: time) }
        var components = DateComponents(year: 2026, month: 11, day: 23 + index)
        components.hour = parts[0]
        components.minute = parts[1]
        return Calendar.current.date(from: components)!
    }
}

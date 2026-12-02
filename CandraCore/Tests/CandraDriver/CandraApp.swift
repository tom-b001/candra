import CandraCore
import Foundation

/// A meeting as the list shows it.
public struct ListedMeeting: Equatable, Sendable {
    public let day: String
    public let time: String
    public let duration: String
    public let title: String

    public init(day: String, time: String, duration: String, title: String) {
        self.day = day
        self.time = time
        self.duration = duration
        self.title = title
    }
}

/// A turn as the transcript shows it.
public struct ShownTurn: Equatable, Sendable {
    public let speaker: String
    public let timestamp: String
    public let text: String

    public init(speaker: String, timestamp: String, text: String) {
        self.speaker = speaker
        self.timestamp = timestamp
        self.text = text
    }
}

/// A moment as the feedback shows it.
public struct ShownMoment: Equatable, Sendable {
    public let timestamp: String
    public let quote: String
    public let quadrant: Quadrant

    public init(timestamp: String, quote: String, quadrant: Quadrant) {
        self.timestamp = timestamp
        self.quote = quote
        self.quadrant = quadrant
    }
}

/// A dot on the 2×2 as shown: the moment's time and its quadrant.
public struct ShownDot: Equatable, Sendable {
    public let timestamp: String
    public let quadrant: Quadrant

    public init(timestamp: String, quadrant: Quadrant) {
        self.timestamp = timestamp
        self.quadrant = quadrant
    }
}

/// One line of the breakdown under the headline: how many moments fell in a quadrant.
public struct ShownCount: Equatable, Sendable, CustomStringConvertible {
    public let quadrant: Quadrant
    public let count: Int

    public init(quadrant: Quadrant, count: Int) {
        self.quadrant = quadrant
        self.count = count
    }

    public var description: String { "\(count) \(quadrant)" }
}

/// Drives Candra in-process through CandraCore's top-level operations, as the app does.
public final class CandraApp: @unchecked Sendable {
    private let shelf: MeetingShelf
    private let session: AnalysisSession
    private var selection: Int?
    private var subject: AnalysisSubject = .you
    private let commandSetting: AgentCommandSetting
    private let echoSetting: EchoSetting

    public init(hexFolder: URL, settings: any SettingsStore, feedbackFolder: URL) {
        commandSetting = AgentCommandSetting(store: settings)
        echoSetting = EchoSetting(store: settings)
        shelf = MeetingShelf(
            setting: HexFolderSetting(store: settings, defaultFolder: hexFolder),
            titles: TitleStore(folder: feedbackFolder))
        session = AnalysisSession(store: FeedbackStore(folder: feedbackFolder))
    }

    public func open() async throws {
        shelf.start()
    }

    /// Picks that folder in Settings.
    public func chooseHexFolder(_ folder: URL) {
        shelf.choose(folder)
        selection = nil
    }

    /// Presses "Use default" in Settings.
    public func useDefaultHexFolder() {
        shelf.useDefault()
        selection = nil
    }

    public var message: String? { shelf.problem }
    private var openedMeeting: Meeting? { shelf.opened }

    public var listed: [ListedMeeting] {
        shelf.meetings.map(Self.describe)
    }

    /// Picks the listed meeting on that weekday and "HH:mm" in the list.
    public func openMeeting(day: String, time: String) throws {
        guard let meeting = shelf.meetings.first(where: { Self.describe($0).day == day && Self.describe($0).time == time })
        else { throw MeetingLibraryError.meetingNotFound("\(day) \(time)") }
        try shelf.open(fileName: meeting.fileName)
        selection = nil
        subject = .you
    }

    /// Renames the listed meeting on that weekday and "HH:mm"; a blank name resets it.
    public func renameMeeting(day: String, time: String, to title: String) throws {
        try shelf.rename(fileName: try listedFileName(day: day, time: time), to: title)
    }

    /// Chooses "Reset to Hex name" on that listed meeting.
    public func resetMeetingName(day: String, time: String) throws {
        try shelf.resetTitle(fileName: try listedFileName(day: day, time: time))
    }

    private func listedFileName(day: String, time: String) throws -> String {
        guard let meeting = shelf.meetings.first(where: { Self.describe($0).day == day && Self.describe($0).time == time })
        else { throw MeetingLibraryError.meetingNotFound("\(day) \(time)") }
        return meeting.fileName
    }

    /// Switches the opened meeting to show and analyse this subject.
    public func switchTo(_ subject: AnalysisSubject) {
        self.subject = subject
        selection = nil
    }

    /// Presses Analyse on the opened meeting, running `command` as the agent.
    public func analyse(using command: [String]) async {
        guard let openedMeeting else { return }
        selection = nil
        await session.analyse(openedMeeting, subject: subject, using: Analyst(command: command))
    }

    /// Presses Analyse on the opened meeting, finding the agent as the app does, on this machine.
    public func analyse(on machine: AgentEnvironment) async {
        guard let openedMeeting else { return }
        selection = nil
        let custom = commandSetting.custom
        await session.analyse(
            openedMeeting, subject: subject,
            making: {
                let command = try AgentCommand.resolve(
                    custom: custom, agentcmd: machine.agentcmd, searchPath: machine.searchPath)
                guard let program = command.first, machine.owns(program) else {
                    throw AnalysisError.agentFailed("\(command.first ?? "nothing") isn't an agent installed on this spec's machine")
                }
                return Analyst(command: command)
            })
    }

    /// Sets the custom AI command in Settings.
    public func setAICommand(_ command: String) {
        commandSetting.set(command)
    }

    /// Presses "Use automatic" in Settings.
    public func useAutomaticAICommand() {
        commandSetting.useAutomatic()
    }

    /// The verdict the list marks the meeting on that weekday and "HH:mm" with; nil when it has no mark.
    public func markedQuadrant(day: String, time: String) throws -> Quadrant? {
        guard let meeting = shelf.meetings.first(where: { Self.describe($0).day == day && Self.describe($0).time == time })
        else { throw MeetingLibraryError.meetingNotFound("\(day) \(time)") }
        return session.overall(of: meeting)
    }

    /// The opened meeting's feedback as the AI answered it, or nil if there is none.
    private var analysed: Feedback? {
        guard let openedMeeting, case .result(let feedback) = session.state(of: openedMeeting, subject: subject)
        else { return nil }
        return feedback
    }

    /// The places of the opened meeting's dismissed moments.
    private var dismissed: Set<Int> {
        openedMeeting.map { session.dismissed(in: $0, subject: subject) } ?? []
    }

    /// The opened meeting's feedback as shown (without its dismissed moments), or nil if there is none.
    public var feedback: Feedback? { analysed?.without(momentsAt: dismissed) }

    /// The 2×2 as the app draws it; nil without feedback or with every moment dismissed.
    private var shownPlot: QuadrantPlot? {
        guard let analysed, feedback?.moments.isEmpty == false else { return nil }
        return QuadrantPlot(analysed, dismissed: dismissed)
    }

    /// The headline over the opened meeting's feedback, or nil if there is none.
    public var shownHeadline: String? { feedback?.headline(for: subject) }

    /// The breakdown under the headline, in the order shown.
    public var shownBreakdown: [ShownCount] {
        (feedback?.breakdown ?? []).map { ShownCount(quadrant: $0.quadrant, count: $0.count) }
    }

    /// The note that the opened meeting's feedback couldn't be saved, or nil.
    public var saveMessage: String? { openedMeeting.flatMap { session.saveProblem(of: $0, subject: subject) } }

    /// The opened meeting's analysis error as shown, or "No meeting is open".
    public var analysisMessage: String? {
        guard let openedMeeting else { return "No meeting is open" }
        guard case .error(let message) = session.state(of: openedMeeting, subject: subject) else { return nil }
        return message
    }

    /// The moments as shown, in order.
    public var shownMoments: [ShownMoment] {
        (feedback?.moments ?? []).map {
            ShownMoment(timestamp: $0.timestampText, quote: $0.quote, quadrant: $0.quadrant)
        }
    }

    /// The pointer of the moment at this time, nil when it has none or there is no such moment.
    public func shownPointer(at timestamp: String) -> String?? {
        let moment = feedback?.moments.first(where: { $0.timestampText == timestamp })
        return moment.map { $0.pointer }
    }

    /// Whether any number, other than a moment's timestamp, is part of the feedback as shown. A moment's care and
    /// challenge only place its dot, so they are not shown.
    public var feedbackShowsANumber: Bool {
        guard let feedback, let data = try? JSONEncoder().encode(feedback),
            let json = try? JSONSerialization.jsonObject(with: data)
        else { return false }
        return Self.containsNumber(json, key: nil, inMoment: false)
    }

    private static func containsNumber(_ json: Any, key: String?, inMoment: Bool) -> Bool {
        if let object = json as? [String: Any] {
            return object.contains { containsNumber($0.value, key: $0.key, inMoment: inMoment || $0.key == "moments") }
        }
        if let array = json as? [Any] {
            return array.contains { containsNumber($0, key: key, inMoment: inMoment) }
        }
        return json is NSNumber && key != "timestamp" && !(inMoment && (key == "care" || key == "challenge"))
    }

    /// The 2×2 as shown: the emphasised quadrant and the dots in order. Nil when there is no feedback.
    public var plot: (overall: Quadrant, dots: [ShownDot])? {
        shownPlot.map { plot in
            (plot.overall, plot.dots.map { ShownDot(timestamp: $0.timestampText, quadrant: $0.quadrant) })
        }
    }

    /// How far right the dot at this time sits, 0 (left) to 1 (right); nil when there is no such dot.
    public func dotAcross(at timestamp: String) -> Double? {
        shownPlot?.dots.first { $0.timestampText == timestamp }?.x
    }

    /// The pairs of dots (as their numbers) that touch, a dot being `QuadrantPlot.dotSize` across.
    public var overlappingDots: [[Int]] {
        let dots = shownPlot?.dots ?? []
        return dots.indices.flatMap { i in
            dots.indices.filter { $0 > i }.compactMap { j -> [Int]? in
                let (dx, dy) = (dots[j].x - dots[i].x, dots[j].y - dots[i].y)
                return (dx * dx + dy * dy).squareRoot() < QuadrantPlot.dotSize * 0.999 ? [dots[i].number, dots[j].number] : nil
            }
        }
    }

    /// The numbers of the dots that are not wholly inside their moment's quadrant.
    public var dotsOutsideTheirQuadrant: [Int] {
        let r = QuadrantPlot.dotSize / 2
        let moments = analysed?.moments ?? []
        return (shownPlot?.dots ?? []).filter { dot in
            let (moreCare, moreChallenge) =
                switch moments[dot.number - 1].quadrant {
                case .radicalCandor: (true, true)
                case .ruinousEmpathy: (true, false)
                case .obnoxiousAggression: (false, true)
                case .manipulativeInsincerity: (false, false)
                }
            let xs = moreChallenge ? (0.5 + r - 1e-9)...(1 - r + 1e-9) : (r - 1e-9)...(0.5 - r + 1e-9)
            let ys = moreCare ? (0.5 + r - 1e-9)...(1 - r + 1e-9) : (r - 1e-9)...(0.5 - r + 1e-9)
            return !xs.contains(dot.x) || !ys.contains(dot.y)
        }.map(\.number)
    }

    /// Clicks the dot of the moment at this time.
    public func clickDot(at timestamp: String) {
        selection = shownPlot?.dots
            .first { $0.timestampText == timestamp }?.selection
    }

    /// The transcript line scrolled to and highlighted, as its timestamp; nil when none.
    public var shownTranscriptLine: String? {
        guard let openedMeeting, let index = jumpedTurn else { return nil }
        return openedMeeting.turns[index].timestampText
    }

    private var jumpedTurn: Int? { selection.flatMap { openedMeeting?.turnIndex(at: $0) } }

    /// The positions of the opened meeting's turns the transcript shows.
    private var shownTurns: [Int] {
        openedMeeting?.shownTurns(showingEchoes: echoSetting.showsEchoes, revealing: jumpedTurn) ?? []
    }

    /// The timestamp of the moment marked in the list; nil when none.
    public var markedMoment: String? {
        feedback?.moments.first { $0.selection == selection }?.timestampText
    }

    /// Dismisses the moment at this time. False when no moment shown is at that time.
    public func dismissMoment(at timestamp: String) -> Bool {
        guard let openedMeeting, let index = momentIndex(at: timestamp, dismissed: false) else { return false }
        session.dismiss(momentAt: index, of: openedMeeting, subject: subject)
        return true
    }

    /// Restores the dismissed moment at this time. False when no dismissed moment is at that time.
    public func restoreMoment(at timestamp: String) -> Bool {
        guard let openedMeeting, let index = momentIndex(at: timestamp, dismissed: true) else { return false }
        session.restore(momentAt: index, of: openedMeeting, subject: subject)
        return true
    }

    private func momentIndex(at timestamp: String, dismissed isDismissed: Bool) -> Int? {
        let dismissed = dismissed
        return analysed?.moments.indices.first {
            analysed?.moments[$0].timestampText == timestamp && dismissed.contains($0) == isDismissed
        }
    }

    /// The line saying how many moments are dismissed, or nil when none are.
    public var dismissedNote: String? { analysed == nil ? nil : Feedback.dismissedText(dismissed.count) }

    /// What the feedback says when every moment is dismissed, or nil.
    public var nothingLeftMessage: String? {
        feedback?.moments.isEmpty == true ? Feedback.nothingLeftToJudge : nil
    }

    /// The opened meeting's header as shown.
    public var opened: ListedMeeting? { openedMeeting.map(Self.describe) }

    /// The opened meeting's turns, in order, as shown.
    public var transcript: [ShownTurn] {
        guard let openedMeeting else { return [] }
        return shownTurns.map { openedMeeting.turns[$0] }.map {
            ShownTurn(speaker: $0.speaker.rawValue, timestamp: $0.timestampText, text: $0.text)
        }
    }

    /// The timestamps of the transcript lines shown dimmed (your lines that echo the room), in order.
    public var dimmedTranscriptLines: [String] {
        guard let openedMeeting else { return [] }
        return shownTurns.filter(openedMeeting.echoes.contains).map { openedMeeting.turns[$0].timestampText }
    }

    /// The quiet line at the top of the transcript about your echoed lines, or nil when there is none.
    public var echoBar: (text: String, button: String)? {
        openedMeeting?.echoBar(showingEchoes: echoSetting.showsEchoes).map { ($0.text, $0.button) }
    }

    /// Presses Show (true) or Hide (false) on the line about echoed lines.
    public func showEchoes(_ shows: Bool) {
        echoSetting.show(shows)
    }

    /// Clicks the timestamp link `timestamp` ("00:12") in the feedback's text; false when the feedback has no such link.
    public func clickTimestamp(_ timestamp: String) -> Bool {
        guard let feedback else { return false }
        let texts = [feedback.overall.summary, feedback.reliability.note, feedback.cantShow] + feedback.tips
            + feedback.moments.map(\.why)
        let mentions = texts.flatMap { text in Meeting.timestampMentions(in: text).map { (String(text[$0.range]), $0.seconds) } }
        guard let seconds = mentions.first(where: { $0.0 == timestamp })?.1 else { return false }
        selection = seconds
        return true
    }

    /// The quiet line above your feedback on lines left out as echoes, or nil when it isn't shown.
    public var echoNote: String? {
        guard subject == .you, feedback != nil else { return nil }
        return openedMeeting?.echoNote
    }

    /// What the opened meeting says when nothing was said.
    public var emptyTranscriptMessage: String? { openedMeeting?.emptyTranscriptMessage }

    public var listedMeetings: [String] { listed.map(\.title) }

    /// Waits up to `seconds` for the list to satisfy `condition`.
    public func wait(seconds: Double = 5, until condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(seconds)
        while !condition() && Date() < deadline {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    private static func describe(_ meeting: Meeting) -> ListedMeeting {
        return ListedMeeting(
            day: format("EEEE", meeting.date), time: format("HH:mm", meeting.date),
            duration: meeting.durationText, title: meeting.title)
    }

    private static func format(_ pattern: String, _ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

import Foundation

public enum AnalysisError: Error, Equatable, LocalizedError {
    case nothingOfYoursToAnalyse
    case nothingOfTheirsToAnalyse
    case agentFailed(String)
    case noAgentFound
    case invalidAnswer(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .nothingOfYoursToAnalyse: "There is nothing of yours to analyse in this meeting."
        case .nothingOfTheirsToAnalyse: "There is nothing of theirs to analyse in this meeting."
        case .agentFailed(let error): "The analysis failed: \(error)"
        case .noAgentFound:
            "No AI agent was found. Install claude, opencode or pi, or set an AI command in Settings."
        case .invalidAnswer(let reason): "The answer couldn't be used: \(reason)"
        case .cancelled: "The analysis was cancelled."
        }
    }
}

/// Runs the AI over a meeting and returns candor feedback.
public struct Analyst: Sendable {
    /// The command to run. The prompt is added as its last argument, or sent on stdin when the command is `claude` or `pi`.
    public let command: [String]

    public init(command: [String]) {
        self.command = command
    }

    /// Asks the AI, once, about the meeting. A meeting where the subject said nothing never reaches it.
    public func analyse(_ meeting: Meeting, subject: AnalysisSubject = .you) async throws -> Feedback {
        guard !Self.allowedTimes(in: meeting, for: subject).isEmpty else {
            switch subject {
            case .you: throw AnalysisError.nothingOfYoursToAnalyse
            case .them: throw AnalysisError.nothingOfTheirsToAnalyse
            }
        }
        let answer: String
        do {
            answer = try await AgentProcess(command: command).run(prompt: Self.prompt(for: meeting, subject: subject))
        } catch let failure as AgentProcess.Failure {
            throw Task.isCancelled ? AnalysisError.cancelled : AnalysisError.agentFailed(failure.message)
        }
        if Task.isCancelled { throw AnalysisError.cancelled }
        return try Self.feedback(from: answer, for: meeting, subject: subject)
    }

    /// Reads the AI's answer against the contract (`contract/feedback.md`), stripping a markdown code
    /// fence if it has one. Any break rejects the whole answer, with the reason in plain words.
    static func feedback(from answer: String, for meeting: Meeting, subject: AnalysisSubject = .you) throws -> Feedback {
        var text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            text = String(text.drop(while: { $0 != "\n" }).dropFirst())
            if let end = text.range(of: "```", options: .backwards) { text = String(text[..<end.lowerBound]) }
        }
        var feedback: Feedback
        do {
            feedback = try JSONDecoder().decode(Feedback.self, from: Data(text.utf8))
        } catch let error as DecodingError {
            throw AnalysisError.invalidAnswer(Self.describe(error))
        } catch {
            throw AnalysisError.invalidAnswer("it wasn't JSON")
        }
        // Feedback saved before headlines has none, so only an answer must have one.
        if feedback.overall.headline == nil { throw AnalysisError.invalidAnswer("overall.headline is missing") }
        // A blank pointer is no pointer.
        feedback = Feedback(
            overall: feedback.overall, reliability: feedback.reliability, meetingType: feedback.meetingType,
            moments: feedback.moments.map { moment in
                guard let pointer = moment.pointer, pointer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                else { return moment }
                return Moment(
                    timestamp: moment.timestamp, quote: moment.quote, quadrant: moment.quadrant, why: moment.why,
                    pointer: nil, care: moment.care, challenge: moment.challenge)
            },
            tips: feedback.tips, cantShow: feedback.cantShow)
        let allowed = Set(Self.allowedTimes(in: meeting, for: subject))
        if let problem = Self.problem(with: feedback, allowedTimes: allowed, subject: subject) { throw AnalysisError.invalidAnswer(problem) }
        return feedback
    }

    /// The offsets of the turns a moment may cite when coaching the subject, in order: You's turns, except echoes of
    /// the room, for You; Them's for Them.
    static func allowedTimes(in meeting: Meeting, for subject: AnalysisSubject) -> [Int] {
        let turns = meeting.turnsShown(for: subject).filter { $0.speaker == subject.speaker }
        return Set(turns.map(\.offset)).sorted()
    }

    /// What breaks the contract in this feedback, in plain words, or nil. Without `allowedTimes` (the offsets of the
    /// subject's turns) a moment's time isn't checked against the meeting.
    static func problem(with feedback: Feedback, allowedTimes: Set<Int>?, subject: AnalysisSubject = .you) -> String? {
        func blank(_ text: String) -> Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if let headline = feedback.overall.headline, blank(headline) { return "the headline is empty" }
        if blank(feedback.overall.summary) { return "the overall summary is empty" }
        if blank(feedback.reliability.note) { return "the reliability note is empty" }
        if blank(feedback.meetingType) { return "the meeting type is empty" }
        if blank(feedback.cantShow) { return "the line on what a transcript can't show is empty" }
        if feedback.moments.isEmpty {
            return "it has no moments, and it needs at least 1"
        }
        for (index, moment) in feedback.moments.enumerated() {
            let number = "moment \(index + 1)"
            if blank(moment.quote) { return "\(number) has no quote" }
            if blank(moment.why) { return "\(number) has no reason (why)" }
            if !(0...1).contains(moment.care) || !(0...1).contains(moment.challenge) {
                return "\(number) has a care or challenge outside 0 to 1"
            }
            if !moment.quadrant.agrees(care: moment.care, challenge: moment.challenge) {
                return "\(number) is \(moment.quadrant.rawValue), which doesn't match its care and challenge"
            }
            if let allowedTimes, !allowedTimes.contains(moment.timestamp) {
                let why =
                    switch subject {
                    case .you: "when you didn't speak"
                    case .them: "when they didn't speak"
                    }
                return "\(number) is at \(moment.timestampText), \(why)"
            }
            if index > 0, moment.timestamp < feedback.moments[index - 1].timestamp {
                return "the moments aren't in transcript order"
            }
        }
        if !(2...3).contains(feedback.tips.count) { return "it has \(feedback.tips.count) tips, and it needs 2 or 3" }
        if feedback.tips.contains(where: blank) { return "a tip is empty" }
        return nil
    }

    private static func describe(_ error: DecodingError) -> String {
        let context: DecodingError.Context
        switch error {
        case .keyNotFound(let key, let inner):
            return "\(Self.path(inner.codingPath + [key])) is missing"
        case .dataCorrupted(let inner) where inner.codingPath.isEmpty:
            return "it wasn't JSON"
        case .typeMismatch(_, let inner), .valueNotFound(_, let inner), .dataCorrupted(let inner):
            context = inner
        @unknown default:
            return "it doesn't follow the format"
        }
        if context.codingPath.isEmpty { return "it isn't in the expected format" }
        return "\(Self.path(context.codingPath)) is missing or isn't one of the allowed values"
    }

    private static func path(_ keys: [any CodingKey]) -> String {
        keys.map { $0.intValue.map { "[\($0 + 1)]" } ?? $0.stringValue }
            .joined(separator: ".").replacingOccurrences(of: ".[", with: "[")
    }
}

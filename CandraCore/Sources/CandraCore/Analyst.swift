import Foundation

public enum AnalysisError: Error, Equatable, LocalizedError {
    case nothingOfYoursToAnalyse
    case agentFailed(String)
    case noAgentFound
    case invalidAnswer(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .nothingOfYoursToAnalyse: "There is nothing of yours to analyse in this meeting."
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

    /// Asks the AI, once, about the meeting. A meeting where You said nothing never reaches it.
    public func analyse(_ meeting: Meeting, subject: AnalysisSubject = .you) async throws -> Feedback {
        guard meeting.turns.contains(where: { $0.speaker == .you }) else {
            throw AnalysisError.nothingOfYoursToAnalyse
        }
        let answer: String
        do {
            answer = try await AgentProcess(command: command).run(prompt: Self.prompt(for: meeting))
        } catch let failure as AgentProcess.Failure {
            throw Task.isCancelled ? AnalysisError.cancelled : AnalysisError.agentFailed(failure.message)
        }
        if Task.isCancelled { throw AnalysisError.cancelled }
        return try Self.feedback(from: answer, for: meeting)
    }

    /// Reads the AI's answer against the contract (`contract/feedback.md`), stripping a markdown code
    /// fence if it has one. Any break rejects the whole answer, with the reason in plain words.
    static func feedback(from answer: String, for meeting: Meeting) throws -> Feedback {
        var text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            text = String(text.drop(while: { $0 != "\n" }).dropFirst())
            if let end = text.range(of: "```", options: .backwards) { text = String(text[..<end.lowerBound]) }
        }
        let feedback: Feedback
        do {
            feedback = try JSONDecoder().decode(Feedback.self, from: Data(text.utf8))
        } catch let error as DecodingError {
            throw AnalysisError.invalidAnswer(Self.describe(error))
        } catch {
            throw AnalysisError.invalidAnswer("it wasn't JSON")
        }
        let yourTimes = Set(meeting.turns.filter { $0.speaker == .you }.map { $0.offset })
        if let problem = Self.problem(with: feedback, yourTimes: yourTimes) { throw AnalysisError.invalidAnswer(problem) }
        return feedback
    }

    /// What breaks the contract in this feedback, in plain words, or nil. Without `yourTimes` (the offsets of
    /// your turns) a moment's time isn't checked against the meeting.
    static func problem(with feedback: Feedback, yourTimes: Set<Int>?) -> String? {
        func blank(_ text: String) -> Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if blank(feedback.overall.summary) { return "the overall summary is empty" }
        if blank(feedback.reliability.note) { return "the reliability note is empty" }
        if blank(feedback.meetingType) { return "the meeting type is empty" }
        if blank(feedback.cantShow) { return "the line on what a transcript can't show is empty" }
        if !(2...5).contains(feedback.moments.count) {
            return "it has \(feedback.moments.count) moments, and it needs 2 to 5"
        }
        for (index, moment) in feedback.moments.enumerated() {
            let number = "moment \(index + 1)"
            if blank(moment.quote) { return "\(number) has no quote" }
            if blank(moment.why) { return "\(number) has no reason (why)" }
            if let pointer = moment.pointer, blank(pointer) { return "\(number) has a blank pointer" }
            if !(0...1).contains(moment.care) || !(0...1).contains(moment.challenge) {
                return "\(number) has a care or challenge outside 0 to 1"
            }
            if !moment.quadrant.agrees(care: moment.care, challenge: moment.challenge) {
                return "\(number) is \(moment.quadrant.rawValue), which doesn't match its care and challenge"
            }
            if let yourTimes, !yourTimes.contains(moment.timestamp) {
                return "\(number) is at \(moment.timestampText), when you didn't speak"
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

import Foundation

public enum AnalysisError: Error, Equatable, LocalizedError {
    case nothingOfYoursToAnalyse
    case agentFailed(String)
    case invalidAnswer(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .nothingOfYoursToAnalyse: "There is nothing of yours to analyse in this meeting."
        case .agentFailed(let error): "The analysis failed: \(error)"
        case .invalidAnswer(let reason): "The answer couldn't be used: \(reason)"
        case .cancelled: "The analysis was cancelled."
        }
    }
}

/// Runs the AI over a meeting and returns candor feedback.
public struct Analyst: Sendable {
    /// The command to run. The prompt is added as its last argument, or sent on stdin when the command is `claude`.
    public let command: [String]

    public init(command: [String]) {
        self.command = command
    }

    /// Asks the AI, once, about the meeting. A meeting where You said nothing never reaches it.
    public func analyse(_ meeting: Meeting) async throws -> Feedback {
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
        return try Self.feedback(from: answer)
    }

    /// Reads the AI's answer, stripping a markdown code fence if it has one.
    static func feedback(from answer: String) throws -> Feedback {
        var text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            text = String(text.drop(while: { $0 != "\n" }).dropFirst())
            if let end = text.range(of: "```", options: .backwards) { text = String(text[..<end.lowerBound]) }
        }
        do {
            return try JSONDecoder().decode(Feedback.self, from: Data(text.utf8))
        } catch {
            throw AnalysisError.invalidAnswer(String(describing: error))
        }
    }
}

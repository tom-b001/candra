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
    /// The command to run. The prompt is added as its last argument.
    public let command: [String]

    public init(command: [String]) {
        self.command = command
    }

    public func analyse(_ meeting: Meeting) async throws -> Feedback {
        throw AnalysisError.invalidAnswer("not built yet")
    }
}

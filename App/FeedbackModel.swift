import CandraCore
import Foundation
import Observation

/// Each meeting's analysis for the app: runs and cancels them, and mirrors the session's state so
/// SwiftUI sees it change. Lives as long as the window, so switching meetings keeps the feedback.
@MainActor
@Observable
final class FeedbackModel {
    private let session = AnalysisSession()
    private var states: [String: AnalysisState] = [:]
    private var runs: [String: Task<Void, Never>] = [:]

    func state(of meeting: Meeting) -> AnalysisState {
        states[meeting.fileName] ?? .idle
    }

    /// Presses Analyse: runs the machine's agent over the meeting, unless it is already running.
    func analyse(_ meeting: Meeting) {
        let key = meeting.fileName
        guard runs[key] == nil else { return }
        states[key] = .running(since: Date())
        let session = session
        runs[key] = Task {
            await session.analyse(meeting, making: { Analyst(command: try AgentCommand.resolve()) })
            states[key] = session.state(of: meeting)
            runs[key] = nil
        }
    }

    /// Stops the agent; the meeting goes back to what it showed before.
    func cancel(_ meeting: Meeting) {
        runs[meeting.fileName]?.cancel()
    }
}

import CandraCore
import Foundation
import Observation

/// Each meeting's analysis for the app: runs and cancels them, and mirrors the session's state so
/// SwiftUI sees it change. Lives as long as the window, so switching meetings keeps the feedback.
@MainActor
@Observable
final class FeedbackModel {
    private let session = AnalysisSession(store: .standard)
    private var states: [String: AnalysisState] = [:]
    private var saveProblems: [String: String] = [:]
    private var runs: [String: Task<Void, Never>] = [:]

    func state(of meeting: Meeting) -> AnalysisState {
        if let state = states[meeting.fileName] { return state }
        let state = session.state(of: meeting)
        states[meeting.fileName] = state
        return state
    }

    /// The overall quadrant of the meeting's feedback, or nil. Reads the mirrored state, so a row updates when
    /// an analysis finishes; before it has been mirrored it asks the session without caching.
    func overall(of meeting: Meeting) -> Quadrant? {
        guard let state = states[meeting.fileName] else { return session.overall(of: meeting) }
        guard case .result(let feedback) = state else { return nil }
        return feedback.overall.quadrant
    }

    /// Plain words saying the feedback couldn't be saved, or nil.
    func saveProblem(of meeting: Meeting) -> String? {
        saveProblems[meeting.fileName]
    }

    /// Presses Analyse: runs the machine's agent over the meeting, unless it is already running.
    func analyse(_ meeting: Meeting) {
        let key = meeting.fileName
        guard runs[key] == nil else { return }
        states[key] = .running(since: Date())
        saveProblems[key] = nil
        let session = session
        runs[key] = Task {
            await session.analyse(meeting, making: { Analyst(command: try AgentCommand.resolve(custom: AgentCommandSetting().custom)) })
            states[key] = session.state(of: meeting)
            saveProblems[key] = session.saveProblem(of: meeting)
            runs[key] = nil
        }
    }

    /// Stops the agent; the meeting goes back to what it showed before.
    func cancel(_ meeting: Meeting) {
        runs[meeting.fileName]?.cancel()
    }
}

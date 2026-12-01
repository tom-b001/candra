import CandraCore
import Foundation
import Observation

/// Each meeting's analysis for the app, per subject (You and Them): runs and cancels them, and
/// mirrors the session's state so SwiftUI sees it change. Lives as long as the window, so switching meetings
/// keeps the feedback and the subject each meeting was showing.
@MainActor
@Observable
final class FeedbackModel {
    private struct Key: Hashable {
        let fileName: String
        let subject: AnalysisSubject

        init(_ meeting: Meeting, _ subject: AnalysisSubject) {
            fileName = meeting.fileName
            self.subject = subject
        }
    }

    private let session = AnalysisSession(store: .standard)
    private var states: [Key: AnalysisState] = [:]
    private var saveProblems: [Key: String] = [:]
    private var runs: [Key: Task<Void, Never>] = [:]
    /// The subject each meeting shows; You when it has none.
    private var chosen: [String: AnalysisSubject] = [:]

    /// The subject the meeting shows.
    func subject(of meeting: Meeting) -> AnalysisSubject {
        chosen[meeting.fileName] ?? .you
    }

    /// Shows another subject's feedback for the meeting.
    func choose(_ subject: AnalysisSubject, for meeting: Meeting) {
        chosen[meeting.fileName] = subject
    }

    func state(of meeting: Meeting, subject: AnalysisSubject) -> AnalysisState {
        let key = Key(meeting, subject)
        if let state = states[key] { return state }
        let state = session.state(of: meeting, subject: subject)
        states[key] = state
        return state
    }

    /// The verdict of the subject's feedback on the meeting (worked out from its moments), or nil. Reads the mirrored state, so it updates
    /// when an analysis finishes; before it has been mirrored it asks the session without caching.
    func quadrant(of meeting: Meeting, subject: AnalysisSubject) -> Quadrant? {
        guard let state = states[Key(meeting, subject)] else { return session.overall(of: meeting, subject: subject) }
        guard case .result(let feedback) = state else { return nil }
        return feedback.verdict
    }

    /// The verdict of Your feedback on the meeting, or nil: the meeting list's mark, which Them's feedback
    /// never changes.
    func overall(of meeting: Meeting) -> Quadrant? {
        quadrant(of: meeting, subject: .you)
    }

    /// Plain words saying the feedback couldn't be saved, or nil.
    func saveProblem(of meeting: Meeting, subject: AnalysisSubject) -> String? {
        saveProblems[Key(meeting, subject)]
    }

    /// Presses Analyse: runs the machine's agent over the meeting for the subject, unless it is already running.
    func analyse(_ meeting: Meeting, subject: AnalysisSubject) {
        let key = Key(meeting, subject)
        guard runs[key] == nil else { return }
        states[key] = .running(since: Date())
        saveProblems[key] = nil
        let session = session
        runs[key] = Task {
            await session.analyse(meeting, subject: subject, making: { Analyst(command: try AgentCommand.resolve(custom: AgentCommandSetting().custom)) })
            states[key] = session.state(of: meeting, subject: subject)
            saveProblems[key] = session.saveProblem(of: meeting, subject: subject)
            runs[key] = nil
        }
    }

    /// Stops the agent; the meeting goes back to what it showed before for that subject.
    func cancel(_ meeting: Meeting, subject: AnalysisSubject) {
        runs[Key(meeting, subject)]?.cancel()
    }
}

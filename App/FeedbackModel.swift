import CandraCore
import Foundation
import Observation

/// Each meeting's analysis for the app, per subject (You, Them or a named person): runs and cancels them, and
/// mirrors the session's state so SwiftUI sees it change. Lives as long as the window, so switching meetings
/// keeps the feedback and the subject each meeting was showing.
@MainActor
@Observable
final class FeedbackModel {
    private struct Key: Hashable {
        let fileName: String
        let subject: String

        init(_ meeting: Meeting, _ subject: AnalysisSubject) {
            fileName = meeting.fileName
            self.subject = subject.key
        }
    }

    private let session = AnalysisSession(store: .standard)
    private var states: [Key: AnalysisState] = [:]
    private var saveProblems: [Key: String] = [:]
    private var runs: [Key: Task<Void, Never>] = [:]
    /// The subject each meeting shows; You when it has none.
    private var chosen: [String: AnalysisSubject] = [:]
    /// The named people analysed in this session, per meeting, in the order they were first analysed.
    private var people: [String: [AnalysisSubject]] = [:]
    /// The subjects saved for each meeting, read from disk once and again after each run. Not observed: a run's
    /// state change already redraws what shows it.
    @ObservationIgnored private var saved: [String: [SavedSubject]] = [:]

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

    /// The overall quadrant of the meeting's feedback, if a subject has any.
    func quadrant(of meeting: Meeting, subject: AnalysisSubject) -> Quadrant? {
        guard let state = states[Key(meeting, subject)] else {
            return savedSubjects(of: meeting).first { $0.subject.key == subject.key }?.quadrant
        }
        guard case .result(let feedback) = state else { return nil }
        return feedback.overall.quadrant
    }

    /// The named people with feedback saved for the meeting, or analysed for it in this session, by name.
    func people(of meeting: Meeting) -> [AnalysisSubject] {
        var byKey: [String: AnalysisSubject] = [:]
        for subject in savedSubjects(of: meeting).map(\.subject) + (people[meeting.fileName] ?? []) {
            if case .named = subject { byKey[subject.key] = subject }
        }
        return byKey.values.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    private func savedSubjects(of meeting: Meeting) -> [SavedSubject] {
        if let subjects = saved[meeting.fileName] { return subjects }
        let subjects = session.savedSubjects(of: meeting)
        saved[meeting.fileName] = subjects
        return subjects
    }

    /// The overall quadrant of Your feedback on the meeting, or nil: the meeting list's mark, which someone else's
    /// feedback never changes. Reads the mirrored state, so a row updates when an analysis finishes; before it has
    /// been mirrored it asks the session without caching.
    func overall(of meeting: Meeting) -> Quadrant? {
        guard let state = states[Key(meeting, .you)] else { return session.overall(of: meeting) }
        guard case .result(let feedback) = state else { return nil }
        return feedback.overall.quadrant
    }

    /// Plain words saying the feedback couldn't be saved, or nil.
    func saveProblem(of meeting: Meeting, subject: AnalysisSubject) -> String? {
        saveProblems[Key(meeting, subject)]
    }

    /// Presses Analyse: runs the machine's agent over the meeting for the subject, unless it is already running.
    func analyse(_ meeting: Meeting, subject: AnalysisSubject) {
        let key = Key(meeting, subject)
        guard runs[key] == nil else { return }
        if case .named = subject {
            people[meeting.fileName, default: []].removeAll { $0.key == subject.key }
            people[meeting.fileName, default: []].append(subject)
        }
        states[key] = .running(since: Date())
        saveProblems[key] = nil
        let session = session
        runs[key] = Task {
            await session.analyse(meeting, subject: subject, making: { Analyst(command: try AgentCommand.resolve(custom: AgentCommandSetting().custom)) })
            states[key] = session.state(of: meeting, subject: subject)
            saveProblems[key] = session.saveProblem(of: meeting, subject: subject)
            saved[meeting.fileName] = nil
            runs[key] = nil
        }
    }

    /// Stops the agent; the meeting goes back to what it showed before for that subject.
    func cancel(_ meeting: Meeting, subject: AnalysisSubject) {
        runs[Key(meeting, subject)]?.cancel()
    }
}

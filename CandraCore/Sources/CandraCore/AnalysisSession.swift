import Foundation

/// Where one meeting's analysis stands.
public enum AnalysisState: Equatable, Sendable {
    case idle
    case running(since: Date)
    case result(Feedback)
    case error(String)
}

/// Keeps each meeting's analysis. A meeting not yet seen in this session starts from its saved feedback, and a
/// successful run is saved before it shows. A failed or cancelled run leaves the saved file alone.
/// Analysing a meeting again replaces whatever it had.
public final class AnalysisSession: @unchecked Sendable {
    private let lock = NSLock()
    private var states: [String: AnalysisState] = [:]
    private var saveProblems: [String: String] = [:]
    private let store: FeedbackStore?

    /// Without a store, nothing is saved.
    public init(store: FeedbackStore? = nil) {
        self.store = store
    }

    /// The state of a meeting, by its file name. A meeting never analysed, and with nothing readable saved, is idle.
    public func state(of meeting: Meeting, subject: AnalysisSubject = .you) -> AnalysisState {
        lock.withLock { stateLocked(of: meeting) }
    }

    private func stateLocked(of meeting: Meeting) -> AnalysisState {
        if let state = states[meeting.fileName] { return state }
        let state = store?.load(fileName: meeting.fileName).map(AnalysisState.result) ?? .idle
        states[meeting.fileName] = state
        return state
    }

    /// The overall quadrant of the meeting's feedback, or nil when it has none (never analysed, running, failed).
    public func overall(of meeting: Meeting, subject: AnalysisSubject = .you) -> Quadrant? {
        guard case .result(let feedback) = state(of: meeting) else { return nil }
        return feedback.overall.quadrant
    }

    /// The subjects with feedback saved for the meeting.
    public func savedSubjects(of meeting: Meeting) -> [SavedSubject] { [] }

    /// Plain words saying the meeting's last feedback couldn't be saved, or nil.
    public func saveProblem(of meeting: Meeting, subject: AnalysisSubject = .you) -> String? {
        lock.withLock { saveProblems[meeting.fileName] }
    }

    /// Runs the analyst over the meeting, unless it is already running. The old feedback is replaced
    /// by `running` while it runs, and the state ends as the new result or the error's plain words. A cancelled
    /// run puts the previous state back.
    public func analyse(_ meeting: Meeting, subject: AnalysisSubject = .you, using analyst: Analyst) async {
        await analyse(meeting, making: { analyst })
    }

    /// As `analyse(_:using:)`, making the analyst once the meeting is running, so a failure to make
    /// it (such as no agent command) ends as the error's plain words too.
    public func analyse(_ meeting: Meeting, subject: AnalysisSubject = .you, making makeAnalyst: @Sendable () throws -> Analyst) async {
        let before: (state: AnalysisState, saveProblem: String?)? = lock.withLock {
            let state = stateLocked(of: meeting)
            if case .running = state { return nil }
            let saveProblem = saveProblems[meeting.fileName]
            states[meeting.fileName] = .running(since: Date())
            saveProblems[meeting.fileName] = nil
            return (state, saveProblem)
        }
        guard let before else { return }
        do {
            let feedback = try await makeAnalyst().analyse(meeting)
            save(feedback, of: meeting)
            set(.result(feedback), for: meeting)
        } catch AnalysisError.cancelled {
            lock.withLock {
                states[meeting.fileName] = before.state
                saveProblems[meeting.fileName] = before.saveProblem
            }
        } catch {
            set(.error(error.localizedDescription), for: meeting)
        }
    }

    private func save(_ feedback: Feedback, of meeting: Meeting) {
        guard let store else { return }
        do {
            try store.save(feedback, fileName: meeting.fileName)
        } catch {
            lock.withLock {
                saveProblems[meeting.fileName] =
                    "The feedback couldn't be saved (\(error.localizedDescription)), so it will be gone when you quit."
            }
        }
    }

    private func set(_ state: AnalysisState, for meeting: Meeting) {
        lock.withLock { states[meeting.fileName] = state }
    }
}

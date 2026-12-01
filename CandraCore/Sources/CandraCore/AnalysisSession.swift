import Foundation

/// Where one meeting's analysis stands.
public enum AnalysisState: Equatable, Sendable {
    case idle
    case running(since: Date)
    case result(Feedback)
    case error(String)
}

/// Keeps each meeting's analysis, for each subject (You, Them or a named person) apart. A meeting not yet seen in this session starts from its saved feedback, and a
/// successful run is saved before it shows. A failed or cancelled run leaves the saved file alone.
/// Analysing a meeting again replaces whatever it had.
public final class AnalysisSession: @unchecked Sendable {
    private let lock = NSLock()
    private struct Key: Hashable {
        let fileName: String
        let subject: String
    }

    private var states: [Key: AnalysisState] = [:]
    private var saveProblems: [Key: String] = [:]
    private let store: FeedbackStore?

    /// Without a store, nothing is saved.
    public init(store: FeedbackStore? = nil) {
        self.store = store
    }

    /// The state of a meeting, by its file name. A meeting never analysed, and with nothing readable saved, is idle.
    public func state(of meeting: Meeting, subject: AnalysisSubject = .you) -> AnalysisState {
        lock.withLock { stateLocked(of: meeting, subject: subject) }
    }

    private func key(_ meeting: Meeting, _ subject: AnalysisSubject) -> Key {
        Key(fileName: meeting.fileName, subject: subject.key)
    }

    private func stateLocked(of meeting: Meeting, subject: AnalysisSubject) -> AnalysisState {
        let key = key(meeting, subject)
        if let state = states[key] { return state }
        let state = store?.load(fileName: meeting.fileName, subject: subject).map(AnalysisState.result) ?? .idle
        states[key] = state
        return state
    }

    /// The overall quadrant of the meeting's feedback, or nil when it has none (never analysed, running, failed).
    public func overall(of meeting: Meeting, subject: AnalysisSubject = .you) -> Quadrant? {
        guard case .result(let feedback) = state(of: meeting, subject: subject) else { return nil }
        return feedback.overall.quadrant
    }

    /// The subjects with feedback saved for the meeting.
    public func savedSubjects(of meeting: Meeting) -> [SavedSubject] {
        store?.savedSubjects(fileName: meeting.fileName) ?? []
    }

    /// Plain words saying the meeting's last feedback couldn't be saved, or nil.
    public func saveProblem(of meeting: Meeting, subject: AnalysisSubject = .you) -> String? {
        lock.withLock { saveProblems[key(meeting, subject)] }
    }

    /// Runs the analyst over the meeting, unless it is already running. The old feedback is replaced
    /// by `running` while it runs, and the state ends as the new result or the error's plain words. A cancelled
    /// run puts the previous state back.
    public func analyse(_ meeting: Meeting, subject: AnalysisSubject = .you, using analyst: Analyst) async {
        await analyse(meeting, subject: subject, making: { analyst })
    }

    /// As `analyse(_:using:)`, making the analyst once the meeting is running, so a failure to make
    /// it (such as no agent command) ends as the error's plain words too.
    public func analyse(_ meeting: Meeting, subject: AnalysisSubject = .you, making makeAnalyst: @Sendable () throws -> Analyst) async {
        let key = key(meeting, subject)
        let before: (state: AnalysisState, saveProblem: String?)? = lock.withLock {
            let state = stateLocked(of: meeting, subject: subject)
            if case .running = state { return nil }
            let saveProblem = saveProblems[key]
            states[key] = .running(since: Date())
            saveProblems[key] = nil
            return (state, saveProblem)
        }
        guard let before else { return }
        do {
            let feedback = try await makeAnalyst().analyse(meeting, subject: subject)
            save(feedback, of: meeting, subject: subject)
            set(.result(feedback), for: meeting, subject: subject)
        } catch AnalysisError.cancelled {
            lock.withLock {
                states[key] = before.state
                saveProblems[key] = before.saveProblem
            }
        } catch {
            set(.error(error.localizedDescription), for: meeting, subject: subject)
        }
    }

    private func save(_ feedback: Feedback, of meeting: Meeting, subject: AnalysisSubject) {
        guard let store else { return }
        do {
            try store.save(feedback, fileName: meeting.fileName, subject: subject)
        } catch {
            lock.withLock {
                saveProblems[key(meeting, subject)] =
                    "The feedback couldn't be saved (\(error.localizedDescription)), so it will be gone when you quit."
            }
        }
    }

    private func set(_ state: AnalysisState, for meeting: Meeting, subject: AnalysisSubject) {
        lock.withLock { states[key(meeting, subject)] = state }
    }
}

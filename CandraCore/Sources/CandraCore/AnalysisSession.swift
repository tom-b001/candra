import Foundation

/// Where one meeting's analysis stands.
public enum AnalysisState: Equatable, Sendable {
    case idle
    case running(since: Date)
    case result(Feedback)
    case error(String)
}

/// Keeps each meeting's analysis, for each subject (You and Them) apart. A meeting not yet seen in this session starts from its saved feedback, and a
/// successful run is saved before it shows. A failed or cancelled run leaves the saved file alone.
/// Analysing a meeting again replaces whatever it had, and brings back its dismissed moments.
public final class AnalysisSession: @unchecked Sendable {
    private let lock = NSLock()
    private struct Key: Hashable {
        let fileName: String
        let subject: AnalysisSubject
    }

    private var states: [Key: AnalysisState] = [:]
    private var saveProblems: [Key: String] = [:]
    private var dismissals: [Key: Set<Int>] = [:]
    private var dismissalProblems: [Key: String] = [:]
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
        Key(fileName: meeting.fileName, subject: subject)
    }

    private func stateLocked(of meeting: Meeting, subject: AnalysisSubject) -> AnalysisState {
        let key = key(meeting, subject)
        if let state = states[key] { return state }
        let state = store?.load(fileName: meeting.fileName, subject: subject).map(AnalysisState.result) ?? .idle
        states[key] = state
        return state
    }

    /// The verdict of the meeting's feedback (worked out from the moments not dismissed), or nil when it has none
    /// (never analysed, running, failed, or every moment dismissed).
    public func overall(of meeting: Meeting, subject: AnalysisSubject = .you) -> Quadrant? {
        guard case .result(let feedback) = state(of: meeting, subject: subject) else { return nil }
        let judged = feedback.without(momentsAt: dismissed(in: meeting, subject: subject))
        return judged.moments.isEmpty ? nil : judged.verdict
    }

    /// The moments dismissed from the meeting's feedback, as places in its moments; none when it has no feedback.
    public func dismissed(in meeting: Meeting, subject: AnalysisSubject = .you) -> Set<Int> {
        lock.withLock { dismissedLocked(in: meeting, subject: subject) }
    }

    private func dismissedLocked(in meeting: Meeting, subject: AnalysisSubject) -> Set<Int> {
        guard case .result(let feedback) = stateLocked(of: meeting, subject: subject) else { return [] }
        let key = key(meeting, subject)
        let dismissed = dismissals[key] ?? store?.loadDismissed(fileName: meeting.fileName, subject: subject) ?? []
        dismissals[key] = dismissed
        return dismissed.filter(feedback.moments.indices.contains)
    }

    /// Dismisses the moment at this place in the meeting's feedback, and saves that. Nothing happens without feedback.
    public func dismiss(momentAt index: Int, of meeting: Meeting, subject: AnalysisSubject = .you) {
        change(meeting, subject: subject) { $0.insert(index) }
    }

    /// Brings back a dismissed moment, and saves that.
    public func restore(momentAt index: Int, of meeting: Meeting, subject: AnalysisSubject = .you) {
        change(meeting, subject: subject) { $0.remove(index) }
    }

    private func change(_ meeting: Meeting, subject: AnalysisSubject, _ edit: (inout Set<Int>) -> Void) {
        let key = key(meeting, subject)
        let changed: Set<Int>? = lock.withLock {
            guard case .result(let feedback) = stateLocked(of: meeting, subject: subject) else { return nil }
            var dismissed = dismissedLocked(in: meeting, subject: subject)
            edit(&dismissed)
            dismissed = dismissed.filter(feedback.moments.indices.contains)
            dismissals[key] = dismissed
            return dismissed
        }
        guard let changed, let store else { return }
        do {
            try store.saveDismissed(changed, fileName: meeting.fileName, subject: subject)
            lock.withLock { dismissalProblems[key] = nil }
        } catch {
            lock.withLock {
                dismissalProblems[key] =
                    "Dismissed moments couldn't be saved (\(error.localizedDescription)), so they will be back when you quit."
            }
        }
    }

    /// Plain words saying the meeting's last feedback, or else its last change of dismissed moments, couldn't be
    /// saved, or nil.
    public func saveProblem(of meeting: Meeting, subject: AnalysisSubject = .you) -> String? {
        lock.withLock { saveProblems[key(meeting, subject)] ?? dismissalProblems[key(meeting, subject)] }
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
            lock.withLock {
                states[key] = .result(feedback)
                dismissals[key] = []
                dismissalProblems[key] = nil
            }
        } catch AnalysisError.cancelled {
            lock.withLock {
                states[key] = before.state
                saveProblems[key] = before.saveProblem
            }
        } catch {
            set(.error(error.localizedDescription), for: meeting, subject: subject)
        }
    }

    /// Saves the new feedback, with none of its moments dismissed.
    private func save(_ feedback: Feedback, of meeting: Meeting, subject: AnalysisSubject) {
        guard let store else { return }
        do {
            try store.saveDismissed([], fileName: meeting.fileName, subject: subject)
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

import Foundation

/// Where one meeting's analysis stands.
public enum AnalysisState: Equatable, Sendable {
    case idle
    case running(since: Date)
    case result(Feedback)
    case error(String)
}

/// Keeps each meeting's analysis for as long as the app is open. Nothing is saved: quitting drops it.
/// Analysing a meeting again replaces whatever it had.
public final class AnalysisSession: @unchecked Sendable {
    private let lock = NSLock()
    private var states: [String: AnalysisState] = [:]

    public init() {}

    /// The state of a meeting, by its file name. A meeting never analysed is idle.
    public func state(of meeting: Meeting) -> AnalysisState {
        lock.withLock { states[meeting.fileName] ?? .idle }
    }

    /// Runs the analyst over the meeting, unless it is already running. The old feedback is replaced
    /// by `running` while it runs, and the state ends as the new result or the error's plain words. A cancelled
    /// run puts the previous state back.
    public func analyse(_ meeting: Meeting, using analyst: Analyst) async {
        await analyse(meeting, making: { analyst })
    }

    /// As `analyse(_:using:)`, making the analyst once the meeting is running, so a failure to make
    /// it (such as no agent command) ends as the error's plain words too.
    public func analyse(_ meeting: Meeting, making makeAnalyst: @Sendable () throws -> Analyst) async {
        let previous: AnalysisState? = lock.withLock {
            if case .running = states[meeting.fileName] { return nil }
            let before = states[meeting.fileName] ?? .idle
            states[meeting.fileName] = .running(since: Date())
            return before
        }
        guard let previous else { return }
        do {
            set(.result(try await makeAnalyst().analyse(meeting)), for: meeting)
        } catch AnalysisError.cancelled {
            set(previous, for: meeting)
        } catch {
            set(.error(error.localizedDescription), for: meeting)
        }
    }

    private func set(_ state: AnalysisState, for meeting: Meeting) {
        lock.withLock { states[meeting.fileName] = state }
    }
}

import Foundation

/// Where one meeting's analysis stands.
public enum AnalysisState: Equatable, Sendable {
    case idle
    case running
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

    /// Runs the analyst over the meeting. The old feedback is dropped when it starts, and the
    /// state ends as the new result or the error's plain words.
    public func analyse(_ meeting: Meeting, using analyst: Analyst) async {
        set(.running, for: meeting)
        do {
            set(.result(try await analyst.analyse(meeting)), for: meeting)
        } catch {
            set(.error(error.localizedDescription), for: meeting)
        }
    }

    private func set(_ state: AnalysisState, for meeting: Meeting) {
        lock.withLock { states[meeting.fileName] = state }
    }
}

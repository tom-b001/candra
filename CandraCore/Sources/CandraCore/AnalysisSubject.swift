import Foundation

/// Who an analysis coaches: You, or Them (the other person in the meeting).
public enum AnalysisSubject: Equatable, Hashable, Sendable {
    case you
    case them

    /// The name as shown: "You" or "Them".
    public var displayName: String {
        switch self {
        case .you: "You"
        case .them: "Them"
        }
    }

    /// The speaker whose turns this subject's moments quote.
    public var speaker: Speaker {
        switch self {
        case .you: .you
        case .them: .them
        }
    }

    /// The part of a feedback file's name after the transcript's: none for You (so older saved feedback still
    /// loads), `.them` for Them.
    var fileSuffix: String {
        switch self {
        case .you: ""
        case .them: ".them"
        }
    }
}

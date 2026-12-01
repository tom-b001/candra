import Foundation

/// Who an analysis coaches: You, Them (the other side of a 1:1), or one named person or role.
public enum AnalysisSubject: Equatable, Hashable, Sendable {
    case you
    case them
    case named(String)
}

/// A subject with feedback saved for a meeting, and that feedback's overall quadrant.
public struct SavedSubject: Equatable, Sendable {
    public let subject: AnalysisSubject
    public let quadrant: Quadrant

    public init(subject: AnalysisSubject, quadrant: Quadrant) {
        self.subject = subject
        self.quadrant = quadrant
    }
}

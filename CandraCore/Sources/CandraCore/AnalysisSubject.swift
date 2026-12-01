import Foundation

/// Who an analysis coaches: You, Them (the other side of a 1:1), or one named person or role.
public enum AnalysisSubject: Equatable, Hashable, Sendable {
    case you
    case them
    case named(String)

    /// The name as shown: "You", "Them", or the person's own words with spaces trimmed.
    public var displayName: String {
        switch self {
        case .you: "You"
        case .them: "Them"
        case .named(let name): name.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// What identifies the subject within one meeting: names that differ only in case, spacing or punctuation
    /// ("Alex", "alex ") are the same person.
    var key: String {
        switch self {
        case .you: "you"
        case .them: "them"
        case .named: "subject-" + slug
        }
    }

    /// The part of a feedback file's name after the transcript's: none for You (so older saved feedback still
    /// loads), `.them` for Them, `.subject-<slug>` for a named person.
    var fileSuffix: String {
        switch self {
        case .you: ""
        case .them: ".them"
        case .named: "." + key
        }
    }

    private var slug: String {
        guard case .named = self else { return "" }
        let words = displayName.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        let slug = words.joined(separator: "-")
        return slug.isEmpty ? displayName.utf8.map { String(format: "%02x", $0) }.joined() : slug
    }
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

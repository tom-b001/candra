import Foundation

/// A timestamp written in free text, such as "02:10" in a tip.
public struct TimestampMention: Equatable, Sendable {
    public let range: Range<String.Index>
    /// Seconds from the start of the meeting.
    public let seconds: Int
}

extension Meeting {
    /// "mm:ss" and "h:mm:ss" in the text. Clock times ("9:30 AM"), ratios ("1:1") and impossible
    /// seconds aren't timestamps.
    public static func timestampMentions(in text: String) -> [TimestampMention] {
        let whole = NSRange(text.startIndex..., in: text)
        return mentionPattern.matches(in: text, range: whole).compactMap { match in
            guard let range = Range(match.range, in: text) else { return nil }
            let parts = text[range].split(separator: ":").compactMap { Int($0) }
            guard let seconds = parts.last, seconds < 60, parts.count == 2 || parts[1] < 60 else { return nil }
            return TimestampMention(range: range, seconds: parts.reduce(0) { $0 * 60 + $1 })
        }
    }

    // A word character, colon or digit on either side means it's part of something longer.
    nonisolated(unsafe) private static let mentionPattern = try! NSRegularExpression(
        pattern: #"(?<![\w:.])(?:\d{1,2}:)?\d{1,2}:\d{2}(?![\w:])(?!\s*[AaPp]\.?[Mm]\b)"#)

    /// The turn to show for a time: your turn at exactly that time, else the turn underway then
    /// (the last one starting at or before it), else the first. Nil when there are no turns.
    public func turnIndex(at seconds: Int) -> Int? {
        if let yours = turns.firstIndex(where: { $0.speaker == .you && $0.offset == seconds }) { return yours }
        return turns.lastIndex { $0.offset <= seconds } ?? (turns.isEmpty ? nil : 0)
    }
}

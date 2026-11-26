import Foundation

/// A parsed Hex transcript.
public struct Meeting: Equatable, Sendable {
    public let fileName: String
    public let title: String
    public let date: Date
    public let duration: TimeInterval

    public init(fileName: String, title: String, date: Date, duration: TimeInterval) {
        self.fileName = fileName
        self.title = title
        self.date = date
        self.duration = duration
    }

    /// Parses a Hex transcript, or returns nil if the text has no Hex `Date` and `Duration`
    /// header. The format is in `contract/hex-transcript.md`.
    public init?(fileName: String, transcript: String) {
        var title: String?
        var date: Date?
        var duration: TimeInterval?
        for line in transcript.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("## ") { break }
            if title == nil, line.hasPrefix("# ") {
                title = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
            } else if let value = Self.value(of: "Date", in: line) {
                date = Self.dateFormatter.date(from: value.replacing("\u{202F}", with: " "))
            } else if let value = Self.value(of: "Duration", in: line) {
                duration = Self.seconds(from: value)
            }
        }
        guard let date, let duration else { return nil }
        self.init(fileName: fileName, title: title ?? fileName, date: date, duration: duration)
    }

    private static func value(of field: String, in line: Substring) -> String? {
        let prefix = "- **\(field):**"
        guard line.hasPrefix(prefix) else { return nil }
        return line.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
    }

    /// "mm:ss" or "h:mm:ss".
    private static func seconds(from text: String) -> TimeInterval? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false).map { Int($0) }
        guard (2...3).contains(parts.count), !parts.contains(nil) else { return nil }
        return TimeInterval(parts.compactMap { $0 }.reduce(0) { $0 * 60 + $1 })
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEEE, MMMM d, yyyy, h:mm a"
        return formatter
    }()

    /// The duration as "mm:ss", or "h:mm:ss" from an hour up.
    public var durationText: String {
        let total = Int(duration)
        let (hours, minutes, seconds) = (total / 3600, total / 60 % 60, total % 60)
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%02d:%02d", minutes, seconds)
    }
}

import Foundation

/// Who spoke: Hex's two labels.
public enum Speaker: String, Equatable, Sendable {
    case you = "You"
    case them = "Them"
}

/// One block of speech.
public struct Turn: Equatable, Sendable {
    public let speaker: Speaker
    /// Seconds from the start of the meeting.
    public let offset: Int
    public let text: String

    public init(speaker: Speaker, offset: Int, text: String) {
        self.speaker = speaker
        self.offset = offset
        self.text = text
    }

    /// The offset as "mm:ss", or "h:mm:ss" from an hour up.
    public var timestampText: String { Meeting.clock(TimeInterval(offset)) }
}

/// A parsed Hex transcript.
public struct Meeting: Equatable, Sendable {
    public let fileName: String
    public let title: String
    public let date: Date
    public let duration: TimeInterval
    public let turns: [Turn]
    /// The positions in `turns` of your turns that echo the room: they closely repeat Them's turn just before.
    public let echoes: Set<Int>

    public init(
        fileName: String, title: String, date: Date, duration: TimeInterval, turns: [Turn] = []
    ) {
        self.turns = turns
        self.echoes = Echo.positions(in: turns)
        self.fileName = fileName
        self.title = title
        self.date = date
        self.duration = duration
    }

    /// The same meeting under another title.
    public func titled(_ title: String) -> Meeting {
        Meeting(fileName: fileName, title: title, date: date, duration: duration, turns: turns)
    }

    /// Parses a Hex transcript, or returns nil if the text has no Hex `Date` and `Duration`
    /// header. The format is in `contract/hex-transcript.md`.
    ///
    /// The list only needs the header, so it passes `parsingTurns: false` and gets no turns.
    public init?(fileName: String, transcript: String, parsingTurns: Bool = true) {
        var title: String?
        var date: Date?
        var duration: TimeInterval?
        let lines = transcript.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        var next = 0
        while next < lines.count {
            let line = lines[next]
            if line.hasPrefix("## ") { break }
            next += 1
            if title == nil, line.hasPrefix("# ") {
                title = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
            } else if let value = Self.value(of: "Date", in: line) {
                date = Self.dateFormatter.date(from: value.replacing("\u{202F}", with: " "))
            } else if let value = Self.value(of: "Duration", in: line) {
                duration = Self.seconds(from: value)
            }
        }
        guard let date, let duration else { return nil }
        let hasTranscript = next < lines.count && lines[next].trimmingCharacters(in: .whitespaces) == "## Transcript"
        self.init(
            fileName: fileName, title: title ?? fileName, date: date, duration: duration,
            turns: hasTranscript && parsingTurns ? Self.turns(in: lines[(next + 1)...]) : [])
    }

    /// Splits the lines after `## Transcript` into turns: a header line `**You** · mm:ss` starts
    /// one, and its text runs to the next header, without leading and trailing blank lines.
    private static func turns(in lines: ArraySlice<Substring>) -> [Turn] {
        var turns: [Turn] = []
        var current: (speaker: Speaker, offset: Int)?
        var text: [Substring] = []

        func finish() {
            guard let current else { return }
            var body = text[...]
            while let first = body.first, first.allSatisfy(\.isWhitespace) { body.removeFirst() }
            while let last = body.last, last.allSatisfy(\.isWhitespace) { body.removeLast() }
            turns.append(Turn(speaker: current.speaker, offset: current.offset, text: body.joined(separator: "\n")))
        }

        for line in lines {
            if let header = header(of: line) {
                finish()
                current = header
                text = []
            } else {
                text.append(line)
            }
        }
        finish()
        return turns
    }

    private static func header(of line: Substring) -> (speaker: Speaker, offset: Int)? {
        for speaker in [Speaker.you, .them] {
            let prefix = "**\(speaker.rawValue)** · "
            if line.hasPrefix(prefix), let offset = seconds(from: String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)) {
                return (speaker, Int(offset))
            }
        }
        return nil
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

    /// What to show instead of turns when nobody said anything.
    public var emptyTranscriptMessage: String? {
        turns.isEmpty ? "Nothing was said in this meeting" : nil
    }

    /// The duration as "mm:ss", or "h:mm:ss" from an hour up.
    public var durationText: String { Self.clock(duration) }

    static func clock(_ interval: TimeInterval) -> String {
        let total = Int(interval)
        let (hours, minutes, seconds) = (total / 3600, total / 60 % 60, total % 60)
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%02d:%02d", minutes, seconds)
    }
}

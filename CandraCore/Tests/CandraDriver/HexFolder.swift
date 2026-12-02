import Foundation

/// One turn Hex saved, as a spec says it: `.you("Morning", at: "00:11")`.
public struct SaidTurn: Equatable, Sendable {
    public let speaker: String
    public let timestamp: String
    public let text: String

    public init(speaker: String, timestamp: String, text: String) {
        self.speaker = speaker
        self.timestamp = timestamp
        self.text = text
    }

    public static func you(_ text: String, at timestamp: String) -> SaidTurn {
        SaidTurn(speaker: "You", timestamp: timestamp, text: text)
    }

    public static func them(_ text: String, at timestamp: String) -> SaidTurn {
        SaidTurn(speaker: "Them", timestamp: timestamp, text: text)
    }
}

/// A temporary Hex folder for one spec. It deletes only the folder it created.
public final class HexFolder: @unchecked Sendable {
    public let url: URL

    public init() {
        url = FileManager.default.temporaryDirectory
            .appending(path: "CandraSpecs-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    private var trashed: URL { url.appendingPathExtension("trashed") }

    deinit {
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: trashed)
    }

    public func create() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    /// Saves a transcript the way Hex does. The file's modified time runs opposite to the
    /// header date, so a list sorted by modified time would come out in the wrong order.
    @discardableResult
    public func saveTranscript(
        date: Date, duration: String, title: String, turns: [SaidTurn]? = nil
    ) throws -> String {
        try create()
        let turns = turns ?? [.you("Hello", at: "00:05"), .them("Hi there", at: "00:09")]
        let body = turns.map { "**\($0.speaker)** · \($0.timestamp)\n\($0.text)\n" }
            .joined(separator: "\n")
        let name = "\(UUID().uuidString).md"
        let text = """
            # \(title)

            - **Date:** \(Self.headerDate.string(from: date))
            - **Duration:** \(duration)

            ## Transcript


            """ + body
        let file = url.appending(path: name)
        try text.write(to: file, atomically: true, encoding: .utf8)
        let reference = Date(timeIntervalSinceReferenceDate: 1_000_000_000)
        let modified = reference.addingTimeInterval(-date.timeIntervalSince(reference))
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path)
        return name
    }

    /// The text of a file in the folder.
    public func text(of name: String) throws -> String {
        try String(contentsOf: url.appending(path: name), encoding: .utf8)
    }

    /// The names of the files in the folder, sorted.
    public func fileNames() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: url.path).sorted()
    }

    /// Deletes a transcript, as Hex's owner would.
    public func removeTranscript(named name: String) throws {
        try FileManager.default.removeItem(at: url.appending(path: name))
    }

    /// Deletes the folder.
    public func remove() throws {
        try FileManager.default.removeItem(at: url)
    }

    /// Moves the folder away to a sibling spot, as dragging it to the Trash does (a rename).
    public func moveAway() throws {
        try FileManager.default.moveItem(at: url, to: trashed)
    }

    /// Saves a file with the given name and text.
    public func saveFile(named name: String, text: String) throws {
        try create()
        try text.write(to: url.appending(path: name), atomically: true, encoding: .utf8)
    }

    private static let headerDate = format("EEEE, MMMM d, yyyy, h:mm a")

    private static func format(_ pattern: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        return formatter
    }
}

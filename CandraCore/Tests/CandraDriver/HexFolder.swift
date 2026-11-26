import Foundation

/// A temporary Hex folder for one spec. It deletes only the folder it created.
public final class HexFolder: @unchecked Sendable {
    public let url: URL

    public init() {
        url = FileManager.default.temporaryDirectory
            .appending(path: "CandraSpecs-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    public func create() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    /// Saves a transcript the way Hex does. The file's modified time runs opposite to the
    /// header date, so a list sorted by modified time would come out in the wrong order.
    public func saveTranscript(date: Date, duration: String, title: String) throws {
        try create()
        let name = "\(Self.fileStamp.string(from: date)) \(title).md"
        let text = """
            # \(title)

            - **Date:** \(Self.headerDate.string(from: date))
            - **Duration:** \(duration)

            ## Transcript

            **You** · 00:05
            Hello

            **Them** · 00:09
            Hi there

            """
        let file = url.appending(path: name)
        try text.write(to: file, atomically: true, encoding: .utf8)
        let reference = Date(timeIntervalSinceReferenceDate: 1_000_000_000)
        let modified = reference.addingTimeInterval(-date.timeIntervalSince(reference))
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path)
    }

    /// Saves a file with the given name and text.
    public func saveFile(named name: String, text: String) throws {
        try create()
        try text.write(to: url.appending(path: name), atomically: true, encoding: .utf8)
    }

    private static let headerDate = format("EEEE, MMMM d, yyyy, h:mm a")
    private static let fileStamp = format("yyyy-MM-dd HHmm")

    private static func format(_ pattern: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        return formatter
    }
}

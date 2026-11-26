import Foundation

/// A temporary stand-in for Candra's own folder (Application Support/Candra) for one spec. It deletes only the folder it created.
public final class FeedbackFolder: @unchecked Sendable {
    public let url: URL

    public init() {
        url = FileManager.default.temporaryDirectory
            .appending(path: "CandraFeedback-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    /// The saved file for the transcript with this file name, if Candra has saved one.
    public func savedFile(forTranscript fileName: String) -> URL? {
        let files = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
        return files.first { $0.lastPathComponent.hasPrefix(fileName) }
    }

    /// Makes the saved file unreadable. False when there is no saved file.
    public func damageSavedFile(forTranscript fileName: String) throws -> Bool {
        guard let file = savedFile(forTranscript: fileName) else { return false }
        try "{ this is not feedback".write(to: file, atomically: true, encoding: .utf8)
        return true
    }

    /// Makes the folder impossible to write to: a plain file stands where it should be.
    public func makeUnwritable() throws {
        try? FileManager.default.removeItem(at: url)
        try "not a folder".write(to: url, atomically: true, encoding: .utf8)
    }
}

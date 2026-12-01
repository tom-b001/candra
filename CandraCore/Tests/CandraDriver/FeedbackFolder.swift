import Foundation

/// A temporary stand-in for Candra's own folder (Application Support/Candra) for one spec. It deletes only the folder it created.
public final class FeedbackFolder: @unchecked Sendable {
    public let url: URL

    public init() {
        url = FileManager.default.temporaryDirectory
            .appending(path: "CandraFeedback-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        try? FileManager.default.removeItem(at: url)
    }

    /// The saved file for the transcript with this file name, if Candra has saved one.
    public func savedFile(forTranscript fileName: String) -> URL? {
        let files = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
        return files.first { $0.lastPathComponent == fileName + ".json" }
    }

    /// Makes the saved file unreadable. False when there is no saved file.
    public func damageSavedFile(forTranscript fileName: String) throws -> Bool {
        guard let file = savedFile(forTranscript: fileName) else { return false }
        try "{ this is not feedback".write(to: file, atomically: true, encoding: .utf8)
        return true
    }

    /// Rewrites the saved file's overall as Candra saved it before headlines: this quadrant (the AI's) and the summary,
    /// with no headline. False when there is no saved file.
    public func rewriteSavedFileAsBeforeHeadlines(forTranscript fileName: String, overall quadrant: String) throws -> Bool {
        guard let file = savedFile(forTranscript: fileName),
            var json = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any],
            let overall = json["overall"] as? [String: Any]
        else { return false }
        json["overall"] = ["quadrant": quadrant, "summary": overall["summary"] ?? ""]
        try JSONSerialization.data(withJSONObject: json).write(to: file, options: .atomic)
        return true
    }

    /// Makes the folder read-only, so nothing can be saved in it.
    public func makeUnwritable() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: url.path)
    }
}

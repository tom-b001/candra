import Foundation

/// Saves each meeting's feedback as one JSON file per transcript and subject, named after the transcript's file name.
/// It never touches the Hex folder.
public struct FeedbackStore: Sendable {
    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// `~/Library/Application Support/Candra/`.
    public static var standard: FeedbackStore {
        FeedbackStore(
            folder: URL.applicationSupportDirectory.appending(path: "Candra", directoryHint: .isDirectory))
    }

    /// The saved feedback for a transcript and subject. A file that is missing, damaged, from an older format or that
    /// breaks the contract (apart from the times of the subject's turns, which need the meeting) counts as not saved.
    public func load(fileName: String, subject: AnalysisSubject = .you) -> Feedback? {
        guard let data = try? Data(contentsOf: file(for: fileName, subject: subject)) else { return nil }
        return Self.decode(data)
    }

    /// Replaces the saved feedback for a transcript and subject, atomically. The other subjects' files stay.
    public func save(_ feedback: Feedback, fileName: String, subject: AnalysisSubject = .you) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(feedback).write(to: file(for: fileName, subject: subject), options: .atomic)
    }

    private static func decode(_ data: Data) -> Feedback? {
        guard let feedback = try? JSONDecoder().decode(Feedback.self, from: data),
            Analyst.problem(with: feedback, allowedTimes: nil) == nil
        else { return nil }
        return feedback
    }

    private struct Dismissals: Codable {
        /// Places in the feedback's moments.
        let moments: [Int]
    }

    /// The moments dismissed from the saved feedback for a transcript and subject, as places in its moments. Kept in a
    /// file beside the feedback's (`….dismissed.json`), so the feedback file stays as the AI answered. A missing or
    /// damaged file counts as none dismissed.
    public func loadDismissed(fileName: String, subject: AnalysisSubject = .you) -> Set<Int> {
        guard let data = try? Data(contentsOf: dismissedFile(for: fileName, subject: subject)),
            let dismissals = try? JSONDecoder().decode(Dismissals.self, from: data)
        else { return [] }
        return Set(dismissals.moments)
    }

    /// Replaces the dismissed moments for a transcript and subject, atomically; none removes the file.
    public func saveDismissed(_ dismissed: Set<Int>, fileName: String, subject: AnalysisSubject = .you) throws {
        let file = dismissedFile(for: fileName, subject: subject)
        guard !dismissed.isEmpty else {
            if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
            return
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(Dismissals(moments: dismissed.sorted())).write(to: file, options: .atomic)
    }

    private func file(for fileName: String, subject: AnalysisSubject) -> URL {
        folder.appending(path: fileName + subject.fileSuffix + ".json")
    }

    private func dismissedFile(for fileName: String, subject: AnalysisSubject) -> URL {
        folder.appending(path: fileName + subject.fileSuffix + ".dismissed.json")
    }
}

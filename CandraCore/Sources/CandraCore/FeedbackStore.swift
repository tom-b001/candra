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

    private func file(for fileName: String, subject: AnalysisSubject) -> URL {
        folder.appending(path: fileName + subject.fileSuffix + ".json")
    }
}

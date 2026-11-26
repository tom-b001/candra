import Foundation

/// Saves each meeting's feedback as one JSON file per transcript, named after the transcript's file name.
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

    /// The saved feedback for a transcript. A file that is missing, damaged, from an older format or that
    /// breaks the contract (apart from your turns' times, which need the meeting) counts as not saved.
    public func load(fileName: String) -> Feedback? {
        guard let data = try? Data(contentsOf: file(for: fileName)),
            let feedback = try? JSONDecoder().decode(Feedback.self, from: data),
            Analyst.problem(with: feedback, yourTimes: nil) == nil
        else { return nil }
        return feedback
    }

    /// Replaces the saved feedback for a transcript, atomically.
    public func save(_ feedback: Feedback, fileName: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(feedback).write(to: file(for: fileName), options: .atomic)
    }

    private func file(for fileName: String) -> URL {
        folder.appending(path: fileName + ".json")
    }
}

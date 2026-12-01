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
        return Self.decode(data, subject: subject)
    }

    /// Replaces the saved feedback for a transcript and subject, atomically. The other subjects' files stay.
    public func save(_ feedback: Feedback, fileName: String, subject: AnalysisSubject = .you) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data: Data
        if case .named = subject {
            data = try encoder.encode(NamedFile(name: subject.displayName, feedback: feedback))
        } else {
            data = try encoder.encode(feedback)
        }
        try data.write(to: file(for: fileName, subject: subject), options: .atomic)
    }

    /// The subjects with readable feedback saved for a transcript: You, then Them, then named people by name.
    public func savedSubjects(fileName: String) -> [SavedSubject] {
        var saved: [SavedSubject] = [.you, .them].compactMap { subject in
            load(fileName: fileName, subject: subject).map { SavedSubject(subject: subject, quadrant: $0.overall.quadrant) }
        }
        let prefix = fileName + ".subject-"
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        let people: [SavedSubject] = files.filter { $0.hasPrefix(prefix) && $0.hasSuffix(".json") }.compactMap { name in
            guard let data = try? Data(contentsOf: folder.appending(path: name)),
                let saved = try? JSONDecoder().decode(NamedFile.self, from: data),
                file(for: fileName, subject: .named(saved.name)).lastPathComponent == name,
                let feedback = Self.decode(data, subject: .named(saved.name))
            else { return nil }
            return SavedSubject(subject: .named(saved.name), quadrant: feedback.overall.quadrant)
        }
        saved += people.sorted { $0.subject.displayName.localizedCaseInsensitiveCompare($1.subject.displayName) == .orderedAscending }
        return saved
    }

    private struct NamedFile: Codable {
        let name: String
        let feedback: Feedback
    }

    private static func decode(_ data: Data, subject: AnalysisSubject) -> Feedback? {
        let feedback: Feedback?
        if case .named = subject {
            feedback = (try? JSONDecoder().decode(NamedFile.self, from: data))?.feedback
        } else {
            feedback = try? JSONDecoder().decode(Feedback.self, from: data)
        }
        guard let feedback, Analyst.problem(with: feedback, allowedTimes: nil) == nil else { return nil }
        return feedback
    }

    private func file(for fileName: String, subject: AnalysisSubject) -> URL {
        folder.appending(path: fileName + subject.fileSuffix + ".json")
    }
}

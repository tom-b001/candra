import Foundation

/// The names you gave meetings in Candra, kept as one small file (`titles.json`) in Candra's own folder, keyed by the
/// transcript's file name. It never touches the Hex folder.
public struct TitleStore: Sendable {
    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// `~/Library/Application Support/Candra/`.
    public static var standard: TitleStore {
        TitleStore(folder: URL.applicationSupportDirectory.appending(path: "Candra", directoryHint: .isDirectory))
    }

    private var file: URL { folder.appending(path: "titles.json") }

    /// The chosen names by transcript file name. A missing or damaged file counts as none.
    public func titles() -> [String: String] {
        guard let data = try? Data(contentsOf: file),
            let titles = try? JSONDecoder().decode([String: String].self, from: data)
        else { return [:] }
        return titles
    }

    /// The names for `set`: none if there's no file yet, but an unreadable file throws, so a rename never wipes the
    /// other names.
    private func namesToChange() throws -> [String: String] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [:] }
        return try JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))
    }

    /// Names a transcript, atomically. A blank name (or nil) removes it, so the Hex title shows again; line breaks
    /// become spaces. Throws, changing nothing, if the saved names can't be read.
    public func set(_ title: String?, for fileName: String) throws {
        var titles = try namesToChange()
        let trimmed = (title ?? "").components(separatedBy: .newlines).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        titles[fileName] = trimmed.isEmpty ? nil : trimmed
        guard !titles.isEmpty else {
            if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
            return
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(titles).write(to: file, options: .atomic)
    }
}

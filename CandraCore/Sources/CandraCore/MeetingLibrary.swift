import Foundation

/// A parsed Hex transcript. Parsing arrives with "List your meetings"; for now a meeting is
/// known only by its transcript's file name.
public struct Meeting: Equatable, Sendable {
    public let fileName: String

    public init(fileName: String) {
        self.fileName = fileName
    }
}

/// The meetings in a Hex folder. Read-only: it never writes to the folder.
public struct MeetingLibrary: Sendable {
    public static let hexFolder = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Documents/Hex Meetings", directoryHint: .isDirectory)

    public let folder: URL

    public init(folder: URL = MeetingLibrary.hexFolder) {
        self.folder = folder
    }

    public func meetings() throws -> [Meeting] {
        try FileManager.default
            .contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "md" }
            .map { Meeting(fileName: $0.lastPathComponent) }
    }
}

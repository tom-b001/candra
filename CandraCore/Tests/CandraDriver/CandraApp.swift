import CandraCore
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
}

/// Drives Candra in-process through CandraCore's top-level operations, as the app does.
public final class CandraApp: @unchecked Sendable {
    private let library: MeetingLibrary
    public private(set) var listedMeetings: [String] = []

    public init(hexFolder: URL) {
        library = MeetingLibrary(folder: hexFolder)
    }

    public func open() async throws {
        listedMeetings = try library.meetings().map(\.fileName)
    }
}

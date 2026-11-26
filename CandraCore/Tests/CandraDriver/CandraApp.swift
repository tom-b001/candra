import CandraCore
import Foundation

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

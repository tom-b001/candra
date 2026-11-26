import CandraCore
import Foundation

/// A meeting as the list shows it.
public struct ListedMeeting: Equatable, Sendable {
    public let day: String
    public let time: String
    public let duration: String
    public let title: String

    public init(day: String, time: String, duration: String, title: String) {
        self.day = day
        self.time = time
        self.duration = duration
        self.title = title
    }
}

/// Drives Candra in-process through CandraCore's top-level operations, as the app does.
public final class CandraApp: @unchecked Sendable {
    private let library: MeetingLibrary
    public private(set) var listed: [ListedMeeting] = []
    public private(set) var message: String?

    public init(hexFolder: URL) {
        library = MeetingLibrary(folder: hexFolder)
    }

    public func open() async throws {
        do {
            listed = try library.meetings().map {
                ListedMeeting(day: "", time: "", duration: "", title: $0.fileName)
            }
        } catch {
            message = error.localizedDescription
        }
    }

    public var listedMeetings: [String] { listed.map(\.title) }

    /// Waits up to `seconds` for the list to satisfy `condition`.
    public func wait(seconds: Double = 3, until condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(seconds)
        while !condition() && Date() < deadline {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }
}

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

/// A turn as the transcript shows it.
public struct ShownTurn: Equatable, Sendable {
    public let speaker: String
    public let timestamp: String
    public let text: String

    public init(speaker: String, timestamp: String, text: String) {
        self.speaker = speaker
        self.timestamp = timestamp
        self.text = text
    }
}

/// Drives Candra in-process through CandraCore's top-level operations, as the app does.
public final class CandraApp: @unchecked Sendable {
    private let library: MeetingLibrary
    private let lock = NSLock()
    private var meetings: [Meeting] = []
    private var watcher: MeetingWatcher?
    private var openedMeeting: Meeting?
    public private(set) var message: String?

    public init(hexFolder: URL) {
        library = MeetingLibrary(folder: hexFolder)
    }

    public func open() async throws {
        do {
            watcher = try library.watch { [weak self] meetings in self?.show(meetings) }
            show(try library.meetings())
        } catch {
            message = error.localizedDescription
        }
    }

    public var listed: [ListedMeeting] {
        lock.withLock { meetings }.map(Self.describe)
    }

    /// Picks the listed meeting on that weekday and "HH:mm" in the list.
    public func openMeeting(day: String, time: String) throws {
        let listed = lock.withLock { meetings }
        guard let meeting = listed.first(where: { Self.describe($0).day == day && Self.describe($0).time == time })
        else { throw MeetingLibraryError.meetingNotFound("\(day) \(time)") }
        openedMeeting = try library.meeting(fileName: meeting.fileName)
    }

    /// The opened meeting's header as shown.
    public var opened: ListedMeeting? { openedMeeting.map(Self.describe) }

    /// The opened meeting's turns, in order, as shown.
    public var transcript: [ShownTurn] {
        (openedMeeting?.turns ?? []).map {
            ShownTurn(speaker: $0.speaker.rawValue, timestamp: $0.timestampText, text: $0.text)
        }
    }

    /// What the opened meeting says when nothing was said.
    public var emptyTranscriptMessage: String? { openedMeeting?.emptyTranscriptMessage }

    public var listedMeetings: [String] { listed.map(\.title) }

    /// Waits up to `seconds` for the list to satisfy `condition`.
    public func wait(seconds: Double = 5, until condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(seconds)
        while !condition() && Date() < deadline {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    private func show(_ meetings: [Meeting]) {
        lock.withLock { self.meetings = meetings }
    }

    private static func describe(_ meeting: Meeting) -> ListedMeeting {
        return ListedMeeting(
            day: format("EEEE", meeting.date), time: format("HH:mm", meeting.date),
            duration: meeting.durationText, title: meeting.title)
    }

    private static func format(_ pattern: String, _ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

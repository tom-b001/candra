import CandraCore
import Foundation
import Testing

struct MeetingLibraryTests {
    private func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func fixture() throws -> String {
        try String(contentsOf: Bundle.module.url(forResource: "real-transcript", withExtension: "md", subdirectory: "Fixtures")!, encoding: .utf8)
    }

    @Test func parsesARealTranscript() throws {
        let meeting = try #require(Meeting(fileName: "a.md", transcript: try fixture()))

        #expect(meeting.title == "Meeting — 9:30 AM")
        #expect(meeting.duration == 21 * 60 + 25)
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: meeting.date)
        #expect((parts.year, parts.month, parts.day, parts.hour, parts.minute) == (2026, 11, 26, 9, 30))
    }

    @Test func parsesHourLongDurations() throws {
        let text = "# T\n\n- **Date:** Tuesday, November 24, 2026, 2:00 PM\n- **Duration:** 1:02:03\n"
        #expect(Meeting(fileName: "a.md", transcript: text)?.duration == 3723)
    }

    @Test func parsesDatesWithANarrowNoBreakSpaceBeforePM() throws {
        let text = "# T\n\n- **Date:** Tuesday, November 24, 2026, 2:00\u{202F}PM\n- **Duration:** 01:00\n"
        #expect(Meeting(fileName: "a.md", transcript: text) != nil)
    }

    @Test func rejectsMarkdownWithoutTheHexHeader() {
        #expect(Meeting(fileName: "a.md", transcript: "# Notes\n\nHello\n") == nil)
        #expect(Meeting(fileName: "a.md", transcript: "# T\n\n- **Date:** not a date\n- **Duration:** 01:00\n") == nil)
        #expect(Meeting(fileName: "a.md", transcript: "# T\n\n- **Date:** Tuesday, November 24, 2026, 2:00 PM\n") == nil)
    }

    @Test func listsTranscriptsNewestFirstAndSkipsOtherFiles() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let transcript = try fixture()
        try transcript.write(to: folder.appending(path: "a.md"), atomically: true, encoding: .utf8)
        try transcript.replacing("November 26", with: "November 27")
            .write(to: folder.appending(path: "b.md"), atomically: true, encoding: .utf8)
        try "# Notes".write(to: folder.appending(path: "c.md"), atomically: true, encoding: .utf8)
        try transcript.write(to: folder.appending(path: "d.txt"), atomically: true, encoding: .utf8)

        let meetings = try MeetingLibrary(folder: folder).meetings()

        #expect(meetings.map(\.fileName) == ["b.md", "a.md"])
    }

    @Test func throwsWhenTheFolderIsMissing() {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        #expect(throws: MeetingLibraryError.hexFolderMissing(folder)) { try MeetingLibrary(folder: folder).meetings() }
    }

    @Test func canBeStoppedFromItsOwnCallback() async throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let holder = WatcherHolder()
        let called = Counter()
        holder.watcher = try MeetingLibrary(folder: folder).watch { _ in
            holder.watcher?.stop()
            called.increment()
        }
        try "x".write(to: folder.appending(path: "a.md"), atomically: true, encoding: .utf8)
        try await Task.sleep(for: .milliseconds(500))
        #expect(called.value == 1)
    }

    @Test func stopsReportingChangesOnceStopped() async throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let calls = Counter()
        let watcher = try MeetingLibrary(folder: folder).watch { _ in calls.increment() }
        watcher.stop()
        try "x".write(to: folder.appending(path: "a.md"), atomically: true, encoding: .utf8)
        try await Task.sleep(for: .milliseconds(500))
        #expect(calls.value == 0)
    }
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    func increment() { lock.withLock { count += 1 } }
    var value: Int { lock.withLock { count } }
}

private final class WatcherHolder: @unchecked Sendable {
    var watcher: MeetingWatcher?
}

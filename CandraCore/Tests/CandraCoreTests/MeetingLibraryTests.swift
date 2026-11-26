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
        #expect(meetings.allSatisfy { $0.turns.isEmpty })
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

struct MeetingTurnsTests {
    private let header = "# T\n\n- **Date:** Tuesday, November 24, 2026, 2:00 PM\n- **Duration:** 1:30:00\n"

    @Test func parsesTheRealTranscriptsTurns() throws {
        let url = Bundle.module.url(forResource: "real-transcript", withExtension: "md", subdirectory: "Fixtures")!
        let meeting = try #require(Meeting(fileName: "a.md", transcript: try String(contentsOf: url, encoding: .utf8)))

        #expect(meeting.turns.prefix(3).map(\.speaker) == [.you, .you, .them])
        #expect(meeting.turns.prefix(3).map(\.offset) == [11, 21, 23])
        #expect(meeting.turns[2].text == "Morning. Morning")
    }

    @Test func trimsBlankLinesAroundTextAndKeepsInnerOnes() throws {
        let text = header + "\n## Transcript\n\n**You** · 00:01\n\n\nOne\n\nTwo\n\n\n**Them** · 1:00:05\nThree\n"
        let meeting = try #require(Meeting(fileName: "a.md", transcript: text))

        #expect(meeting.turns == [
            Turn(speaker: .you, offset: 1, text: "One\n\nTwo"),
            Turn(speaker: .them, offset: 3605, text: "Three"),
        ])
        #expect(meeting.turns.map(\.timestampText) == ["00:01", "1:00:05"])
    }

    @Test func keepsATurnWithNoText() throws {
        let text = header + "\n## Transcript\n\n**You** · 00:01\n\n**Them** · 00:02\nHi\n"
        #expect(try #require(Meeting(fileName: "a.md", transcript: text)).turns.map(\.text) == ["", "Hi"])
    }

    @Test func hasNoTurnsWithoutATranscriptSectionOrAnyTurns() throws {
        #expect(try #require(Meeting(fileName: "a.md", transcript: header)).turns.isEmpty)
        let empty = try #require(Meeting(fileName: "a.md", transcript: header + "\n## Transcript\n\n"))
        #expect(empty.turns.isEmpty)
        #expect(empty.emptyTranscriptMessage == "Nothing was said in this meeting")
    }

    @Test func ignoresTurnLookalikesBeforeTheTranscript() throws {
        let text = header + "\n## Notes\n\n**You** · 00:01\nNot a turn\n"
        #expect(try #require(Meeting(fileName: "a.md", transcript: text)).turns.isEmpty)
    }

    @Test func parsesAMultiHourTranscriptQuickly() throws {
        let turns = (0..<20_000).map { "**\($0 % 2 == 0 ? "You" : "Them")** · \($0 / 3600):\(String(format: "%02d", $0 / 60 % 60)):\(String(format: "%02d", $0 % 60))\nLine one\nLine two\n" }
        let text = header + "\n## Transcript\n\n" + turns.joined(separator: "\n")

        let start = ContinuousClock.now
        let meeting = try #require(Meeting(fileName: "a.md", transcript: text))

        #expect(meeting.turns.count == 20_000)
        #expect(ContinuousClock.now - start < .seconds(10))
    }
}

struct OpeningAMeetingTests {
    private func folder(with files: [String: String]) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, text) in files { try text.write(to: folder.appending(path: name), atomically: true, encoding: .utf8) }
        return folder
    }

    private let transcript = "# T\n\n- **Date:** Tuesday, November 24, 2026, 2:00 PM\n- **Duration:** 10:00\n\n## Transcript\n\n**You** · 00:01\nHi\n"

    @Test func opensAMeetingByFileNameWithItsTurns() throws {
        let folder = try folder(with: ["a.md": transcript])
        defer { try? FileManager.default.removeItem(at: folder) }

        let meeting = try MeetingLibrary(folder: folder).meeting(fileName: "a.md")

        #expect(meeting.turns == [Turn(speaker: .you, offset: 1, text: "Hi")])
    }

    @Test func refusesFilesThatAreMissingNotTranscriptsOrOutsideTheFolder() throws {
        let folder = try folder(with: ["notes.md": "# Notes"])
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = MeetingLibrary(folder: folder)

        #expect(throws: MeetingLibraryError.meetingNotFound("gone.md")) { try library.meeting(fileName: "gone.md") }
        #expect(throws: MeetingLibraryError.meetingNotFound("notes.md")) { try library.meeting(fileName: "notes.md") }
        for name in ["../x.md", "sub/../notes.md", "/etc/passwd", ".", ""] {
            #expect(throws: MeetingLibraryError.meetingNotFound(name)) { try library.meeting(fileName: name) }
        }
    }
}

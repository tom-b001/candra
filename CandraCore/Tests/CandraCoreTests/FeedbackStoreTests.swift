import Foundation
import Testing

@testable import CandraCore

struct FeedbackStoreTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "store-\(UUID().uuidString)")
    var store: FeedbackStore { FeedbackStore(folder: folder) }
    let feedback = try! Analyst.feedback(from: AnalystTests.answer, for: AnalystTests.meeting)

    @Test func savesAndLoadsByTranscriptFileName() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try store.save(feedback, fileName: "a.md")
        #expect(store.load(fileName: "a.md") == feedback)
        #expect(store.load(fileName: "b.md") == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["a.md.json"])
    }

    @Test func savingAgainReplacesTheFile() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try store.save(feedback, fileName: "a.md")
        let other = Feedback(
            overall: .init(headline: "new", summary: "new"), reliability: feedback.reliability,
            meetingType: "x", moments: feedback.moments, tips: feedback.tips, cantShow: "c")
        try store.save(other, fileName: "a.md")
        #expect(store.load(fileName: "a.md") == other)
    }

    @Test func keepsDismissedMomentsInAFileBesideTheFeedbackPerSubject() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try store.save(feedback, fileName: "a.md")
        try store.saveDismissed([1, 0], fileName: "a.md")
        try store.saveDismissed([1], fileName: "a.md", subject: .them)
        #expect(store.loadDismissed(fileName: "a.md") == [0, 1])
        #expect(store.loadDismissed(fileName: "a.md", subject: .them) == [1])
        #expect(store.loadDismissed(fileName: "b.md") == [])
        #expect(store.load(fileName: "a.md") == feedback)
        #expect(
            try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
                == ["a.md.dismissed.json", "a.md.json", "a.md.them.dismissed.json"])
    }

    @Test func dismissingNoneRemovesTheFileAndADamagedOneCountsAsNone() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try store.saveDismissed([], fileName: "a.md")
        try store.saveDismissed([0], fileName: "a.md")
        try store.saveDismissed([], fileName: "a.md")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [])
        try "{ nope".write(to: folder.appending(path: "b.md.dismissed.json"), atomically: true, encoding: .utf8)
        #expect(store.loadDismissed(fileName: "b.md") == [])
    }

    @Test func aDamagedOrContractBreakingFileCountsAsNotSaved() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "{ nope".write(to: folder.appending(path: "damaged.md.json"), atomically: true, encoding: .utf8)
        let oneTip = AnalystTests.answer.replacingOccurrences(of: "\"tips\":[\"a\",\"b\"]", with: "\"tips\":[\"a\"]")
        try oneTip.write(to: folder.appending(path: "broken.md.json"), atomically: true, encoding: .utf8)
        #expect(store.load(fileName: "damaged.md") == nil)
        #expect(store.load(fileName: "broken.md") == nil)
    }

    @Test("S4 a file saved before headlines loads with no headline, and its overall quadrant isn't used")
    func aFileSavedBeforeHeadlinesLoads() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = AnalystTests.answer.replacingOccurrences(of: "\"headline\":\"h\",", with: "")
        try old.write(to: folder.appending(path: "old.md.json"), atomically: true, encoding: .utf8)
        let loaded = try #require(store.load(fileName: "old.md"))
        #expect(loaded.overall.headline == nil)
        #expect(loaded.overall.summary == "s")
        #expect(loaded.verdict == .radicalCandor)
    }

    @Test func aBlankHeadlineCountsAsNotSaved() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let blank = AnalystTests.answer.replacingOccurrences(of: "\"headline\":\"h\"", with: "\"headline\":\"\"")
        try blank.write(to: folder.appending(path: "blank.md.json"), atomically: true, encoding: .utf8)
        #expect(store.load(fileName: "blank.md") == nil)
    }

    @Test func savingIntoAFolderThatCantBeMadeThrows() throws {
        try "x".write(to: folder, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(throws: (any Error).self) { try store.save(feedback, fileName: "a.md") }
    }
}

struct SavedFeedbackSessionTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "session-store-\(UUID().uuidString)")
    let meeting = AnalystTests.meeting

    @Test func aFailedRunKeepsTheSavedFileAndASecondSessionLoadsIt() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = FeedbackStore(folder: folder)
        let saved = try Analyst.feedback(from: AnalystTests.answer, for: meeting)
        try store.save(saved, fileName: meeting.fileName)

        let session = AnalysisSession(store: store)
        #expect(session.state(of: meeting) == .result(saved))
        await session.analyse(meeting, using: Analyst(command: ["/usr/bin/false"]))
        guard case .error = session.state(of: meeting) else {
            Issue.record("expected an error")
            return
        }
        #expect(AnalysisSession(store: store).state(of: meeting) == .result(saved))
    }

    @Test func aCancelledRunKeepsTheNotSavedWarning() async throws {
        let blocked = FileManager.default.temporaryDirectory.appending(path: "blocked-\(UUID().uuidString)")
        try "x".write(to: blocked, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: blocked) }
        let session = AnalysisSession(store: FeedbackStore(folder: blocked))
        let answer = try AnalysisSessionRunTests.script("cat <<'EOF'\n\(AnalystTests.answer)\nEOF\n")
        await session.analyse(meeting, using: Analyst(command: answer))
        #expect(session.saveProblem(of: meeting) != nil)

        let slow = try AnalysisSessionRunTests.script("sleep 30")
        let run = Task { await session.analyse(meeting, using: Analyst(command: slow)) }
        _ = await AnalysisSessionRunTests.waitUntilRunning(session)
        run.cancel()
        await run.value
        #expect(session.saveProblem(of: meeting) != nil)
    }

    @Test func aMeetingWithNothingSavedIsIdle() {
        #expect(AnalysisSession(store: FeedbackStore(folder: folder)).state(of: meeting) == .idle)
    }
}

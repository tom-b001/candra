import Foundation
import Testing

@testable import CandraCore

struct AnalysisSessionTests {
    let session = AnalysisSession()
    let other = Meeting(fileName: "other.md", title: "Other", date: Date(timeIntervalSince1970: 0), duration: 60)

    @Test func aMeetingNeverAnalysedIsIdle() {
        #expect(session.state(of: AnalystTests.meeting) == .idle)
    }

    @Test func keepsEachMeetingsStateApart() async throws {
        // `/usr/bin/false` fails, so the meeting ends in an error while the other stays idle.
        await session.analyse(AnalystTests.meeting, using: Analyst(command: ["/usr/bin/false"]))
        guard case .error = session.state(of: AnalystTests.meeting) else {
            Issue.record("expected an error, got \(session.state(of: AnalystTests.meeting))")
            return
        }
        #expect(session.state(of: other) == .idle)
    }

    @Test func aMeetingWithNothingOfYoursEndsInAnError() async {
        await session.analyse(other, using: Analyst(command: ["/usr/bin/false"]))
        #expect(session.state(of: other) == .error(AnalysisError.nothingOfYoursToAnalyse.localizedDescription))
    }

    @Test func anAgentCommandThatCantBeFoundEndsInAnError() async {
        let missing = URL(filePath: "/nonexistent/agentcmd")
        await session.analyse(
            AnalystTests.meeting, making: { Analyst(command: try AgentCommand.resolve(agentcmd: missing, searchPath: [])) })
        guard case .error(let message) = session.state(of: AnalystTests.meeting) else {
            Issue.record("expected an error, got \(session.state(of: AnalystTests.meeting))")
            return
        }
        #expect(message == AnalysisError.noAgentFound.localizedDescription)
    }
}

struct AnalysisSessionRunTests {
    static let meeting = AnalystTests.meeting

    static func script(_ body: String) throws -> [String] {
        let url = FileManager.default.temporaryDirectory.appending(path: "session-\(UUID().uuidString).sh")
        try ("#!/bin/sh\n" + body).write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return [url.path]
    }

    static func waitUntilRunning(_ session: AnalysisSession) async -> Date? {
        for _ in 0..<250 {
            if case .running(let since) = session.state(of: meeting) { return since }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return nil
    }

    @Test func showsRunningWhileTheAgentWorksAndIgnoresASecondPress() async throws {
        let session = AnalysisSession()
        let analyst = Analyst(command: try Self.script("sleep 3; cat <<'EOF'\n\(AnalystTests.answer)\nEOF\n"))
        let first = Task { await session.analyse(Self.meeting, using: analyst) }
        guard let since = await Self.waitUntilRunning(session) else {
            Issue.record("expected running, got \(session.state(of: Self.meeting))")
            return
        }
        await session.analyse(Self.meeting, using: Analyst(command: ["/usr/bin/false"]))
        #expect(session.state(of: Self.meeting) == .running(since: since))
        await first.value
        guard case .result = session.state(of: Self.meeting) else {
            Issue.record("expected a result, got \(session.state(of: Self.meeting))")
            return
        }
    }

    @Test func aCancelledRunLeavesThePreviousFeedback() async throws {
        let session = AnalysisSession()
        await session.analyse(
            Self.meeting, using: Analyst(command: try Self.script("cat <<'EOF'\n\(AnalystTests.answer)\nEOF\n")))
        let before = session.state(of: Self.meeting)
        let slow = Analyst(command: try Self.script("sleep 5"))
        let run = Task { await session.analyse(Self.meeting, using: slow) }
        #expect(await Self.waitUntilRunning(session) != nil)
        run.cancel()
        await run.value
        #expect(session.state(of: Self.meeting) == before)
    }

    @Test func aFailedSecondRunReplacesTheFeedbackWithTheError() async throws {
        let session = AnalysisSession()
        await session.analyse(
            Self.meeting, using: Analyst(command: try Self.script("cat <<'EOF'\n\(AnalystTests.answer)\nEOF\n")))
        await session.analyse(Self.meeting, using: Analyst(command: ["/usr/bin/false"]))
        guard case .error = session.state(of: Self.meeting) else {
            Issue.record("expected an error, got \(session.state(of: Self.meeting))")
            return
        }
    }

    @Test func dismissedMomentsAreKeptPerSubjectSavedAndClearedByANewAnswer() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "session-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = AnalysisSession(store: FeedbackStore(folder: folder))
        let answer = Analyst(command: try Self.script("cat <<'EOF'\n\(AnalystTests.answer)\nEOF\n"))
        session.dismiss(momentAt: 0, of: Self.meeting)
        #expect(session.dismissed(in: Self.meeting) == [])
        await session.analyse(Self.meeting, using: answer)
        #expect(session.overall(of: Self.meeting) == .radicalCandor)
        session.dismiss(momentAt: 1, of: Self.meeting)
        session.dismiss(momentAt: 7, of: Self.meeting)
        #expect(session.dismissed(in: Self.meeting) == [1])
        #expect(session.dismissed(in: Self.meeting, subject: .them) == [])
        #expect(session.overall(of: Self.meeting) == .manipulativeInsincerity)
        #expect(AnalysisSession(store: FeedbackStore(folder: folder)).dismissed(in: Self.meeting) == [1])
        session.dismiss(momentAt: 0, of: Self.meeting)
        #expect(session.overall(of: Self.meeting) == nil)
        session.restore(momentAt: 0, of: Self.meeting)

        let slow = Analyst(command: try Self.script("sleep 5"))
        let run = Task { await session.analyse(Self.meeting, using: slow) }
        #expect(await Self.waitUntilRunning(session) != nil)
        run.cancel()
        await run.value
        #expect(session.dismissed(in: Self.meeting) == [1])

        await session.analyse(Self.meeting, using: answer)
        #expect(session.dismissed(in: Self.meeting) == [])
        #expect(AnalysisSession(store: FeedbackStore(folder: folder)).dismissed(in: Self.meeting) == [])
    }

    @Test func aDismissalThatCantBeSavedIsReportedUntilOneIs() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "session-\(UUID().uuidString)")
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            try? FileManager.default.removeItem(at: folder)
        }
        let session = AnalysisSession(store: FeedbackStore(folder: folder))
        await session.analyse(
            Self.meeting, using: Analyst(command: try Self.script("cat <<'EOF'\n\(AnalystTests.answer)\nEOF\n")))
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        session.dismiss(momentAt: 0, of: Self.meeting)
        #expect(session.dismissed(in: Self.meeting) == [0])
        #expect(session.saveProblem(of: Self.meeting)?.contains("Dismissed moments couldn't be saved") == true)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        session.restore(momentAt: 0, of: Self.meeting)
        #expect(session.saveProblem(of: Self.meeting) == nil)
    }
}

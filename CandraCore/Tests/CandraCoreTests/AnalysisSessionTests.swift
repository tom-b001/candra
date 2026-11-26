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
}

struct AnalysisSessionRunTests {
    static let meeting = AnalystTests.meeting

    static func script(_ body: String) throws -> [String] {
        let url = FileManager.default.temporaryDirectory.appending(path: "session-\(UUID().uuidString).sh")
        try ("#!/bin/sh\n" + body).write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return [url.path]
    }

    @Test func showsRunningWhileTheAgentWorksAndIgnoresASecondPress() async throws {
        let session = AnalysisSession()
        let analyst = Analyst(command: try Self.script("sleep 1; cat <<'EOF'\n\(AnalystTests.answer)\nEOF\n"))
        let first = Task { await session.analyse(Self.meeting, using: analyst) }
        try await Task.sleep(for: .milliseconds(300))
        guard case .running = session.state(of: Self.meeting) else {
            Issue.record("expected running, got \(session.state(of: Self.meeting))")
            return
        }
        await session.analyse(Self.meeting, using: Analyst(command: ["/usr/bin/false"]))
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
        try await Task.sleep(for: .milliseconds(300))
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
}

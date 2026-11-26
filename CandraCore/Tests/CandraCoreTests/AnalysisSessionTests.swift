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

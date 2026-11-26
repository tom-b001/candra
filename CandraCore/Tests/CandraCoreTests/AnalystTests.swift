import Foundation
import Testing

@testable import CandraCore

struct AnalystTests {
    static let answer = """
        {"overall":{"quadrant":"ruinous-empathy","summary":"s"},
         "reliability":{"level":"low","note":"n"},"meetingType":"stand-up",
         "moments":[{"timestamp":130,"quote":"q","quadrant":"manipulative-insincerity","why":"w","rewrite":"r"}],
         "tips":["a","b"],"cantShow":"c","score":87}
        """

    static let meeting = Meeting(
        fileName: "m.md", title: "Weekly 1:1", date: Date(timeIntervalSince1970: 0), duration: 1285,
        turns: [
            Turn(speaker: .you, offset: 130, text: "Can we agree a date?"),
            Turn(speaker: .them, offset: 135, text: "Friday."),
        ])

    @Test func readsTheContractsNamesAndIgnoresUnknownFields() throws {
        let feedback = try Analyst.feedback(from: Self.answer)
        #expect(feedback.overall.quadrant == .ruinousEmpathy)
        #expect(feedback.reliability.level == .low)
        #expect(feedback.moments.first?.quadrant == .manipulativeInsincerity)
        #expect(feedback.moments.first?.timestampText == "02:10")
    }

    @Test func stripsAMarkdownCodeFence() throws {
        let fenced = "```json\n\(Self.answer)\n```\n"
        #expect(try Analyst.feedback(from: fenced) == Analyst.feedback(from: Self.answer))
    }

    @Test func rejectsAnswerThatIsNotJson() {
        #expect(throws: AnalysisError.self) { try Analyst.feedback(from: "Sure! Here is my feedback.") }
    }

    @Test func promptHasTheMeetingAndThePrinciples() {
        let prompt = Analyst.prompt(for: Self.meeting)
        #expect(prompt.contains("Weekly 1:1"))
        #expect(prompt.contains("21:25"))
        #expect(prompt.contains("[02:10] You: Can we agree a date?"))
        #expect(prompt.contains("[02:15] Them: Friday."))
        #expect(prompt.contains("Radical Candor"))
    }

    @Test func cancellingStopsTheAgent() async throws {
        let script = FileManager.default.temporaryDirectory.appending(path: "slow-\(UUID().uuidString).sh")
        try "#!/bin/sh\nsleep 30\n".write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        defer { try? FileManager.default.removeItem(at: script) }

        let task = Task { try await Analyst(command: [script.path]).analyse(Self.meeting) }
        try await Task.sleep(for: .milliseconds(300))
        let started = Date()
        task.cancel()
        await #expect(throws: AnalysisError.cancelled) { try await task.value }
        #expect(Date().timeIntervalSince(started) < 5)
    }
}

struct AgentCommandTests {
    @Test func readsTheCommandThatAgentcmdPrints() throws {
        let script = FileManager.default.temporaryDirectory.appending(path: "agentcmd-\(UUID().uuidString).sh")
        try "#!/bin/sh\necho \"[\\\"run\\\",\\\"--model\\\",\\\"$1\\\"]\"\n".write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        defer { try? FileManager.default.removeItem(at: script) }
        #expect(try AgentCommand.resolve(model: "opus", agentcmd: script) == ["run", "--model", "opus"])
    }

    @Test func reportsAMissingAgentcmd() {
        #expect(throws: AnalysisError.self) {
            try AgentCommand.resolve(agentcmd: URL(filePath: "/nonexistent/agentcmd"))
        }
    }
}

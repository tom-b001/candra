import Foundation
import Testing

@testable import CandraCore

struct AnalystTests {
    static let answer = """
        {"overall":{"quadrant":"ruinous-empathy","summary":"s"},
         "reliability":{"level":"low","note":"n"},"meetingType":"stand-up",
         "moments":[{"timestamp":130,"quote":"q","quadrant":"manipulative-insincerity","why":"w","pointer":"r"},
                    {"timestamp":300,"quote":"q2","quadrant":"radical-candor","why":"w","pointer":"r"}],
         "tips":["a","b"],"cantShow":"c","score":87}
        """

    static let meeting = Meeting(
        fileName: "m.md", title: "Weekly 1:1", date: Date(timeIntervalSince1970: 0), duration: 1285,
        turns: [
            Turn(speaker: .you, offset: 130, text: "Can we agree a date?"),
            Turn(speaker: .them, offset: 135, text: "Friday."),
            Turn(speaker: .you, offset: 300, text: "I'll write it up"),
        ])

    static func rejection(of answer: String) -> String? {
        do { _ = try Analyst.feedback(from: answer, for: meeting) } catch AnalysisError.invalidAnswer(let reason) {
            return reason
        } catch { return "other error: \(error)" }
        return nil
    }

    @Test func readsTheContractsNamesAndIgnoresUnknownFields() throws {
        let feedback = try Analyst.feedback(from: Self.answer, for: Self.meeting)
        #expect(feedback.overall.quadrant == .ruinousEmpathy)
        #expect(feedback.reliability.level == .low)
        #expect(feedback.moments.first?.quadrant == .manipulativeInsincerity)
        #expect(feedback.moments.first?.timestampText == "02:10")
    }

    @Test func stripsAMarkdownCodeFence() throws {
        let fenced = "```json\n\(Self.answer)\n```\n"
        #expect(
            try Analyst.feedback(from: fenced, for: Self.meeting)
                == Analyst.feedback(from: Self.answer, for: Self.meeting))
    }

    @Test func rejectsAnswerThatIsNotJson() {
        #expect(Self.rejection(of: "Sure! Here is my feedback.") == "it wasn't JSON")
    }

    @Test(arguments: [
        ("\"ruinous-empathy\"", "\"nice\"", "overall.quadrant"),
        ("\"low\"", "\"very high\"", "reliability.level"),
        ("\"manipulative-insincerity\"", "\"mean\"", "moments[1].quadrant"),
        ("\"meetingType\":\"stand-up\",", "", "meetingType is missing"),
        ("\"summary\":\"s\"", "\"summary\":\" \"", "overall summary is empty"),
        ("\"note\":\"n\"", "\"note\":\"\"", "reliability note is empty"),
        ("\"meetingType\":\"stand-up\"", "\"meetingType\":\"\"", "meeting type is empty"),
        ("\"cantShow\":\"c\"", "\"cantShow\":\"\"", "can't show is empty"),
        ("\"quote\":\"q\"", "\"quote\":\"\"", "moment 1 has no quote"),
        ("\"why\":\"w\",\"pointer\":\"r\"},\n", "\"why\":\"\",\"pointer\":\"r\"},\n", "moment 1 has no reason"),
        ("\"quote\":\"q2\",\"quadrant\":\"radical-candor\",\"why\":\"w\",\"pointer\":\"r\"",
         "\"quote\":\"q2\",\"quadrant\":\"radical-candor\",\"why\":\"w\",\"pointer\":\" \"", "moment 2 has a blank pointer"),
        ("\"timestamp\":300", "\"timestamp\":135", "moment 2 is at 02:15, when you didn't speak"),
        ("\"timestamp\":130", "\"timestamp\":131", "moment 1 is at 02:11"),
        ("\"timestamp\":130", "\"timestamp\":400", "moment 1 is at 06:40"),
        ("\"tips\":[\"a\",\"b\"]", "\"tips\":[\"a\"]", "1 tips, and it needs 2 or 3"),
        ("\"tips\":[\"a\",\"b\"]", "\"tips\":[\"a\",\"b\",\"c\",\"d\"]", "4 tips"),
        ("\"tips\":[\"a\",\"b\"]", "\"tips\":[\"a\",\"\"]", "a tip is empty"),
        ("\"tips\":[\"a\",\"b\"]", "\"tips\":[\"a\",3]", "tips"),
    ])
    func rejectsABrokenAnswer(old: String, new: String, reason: String) throws {
        let broken = Self.answer.replacingOccurrences(of: old, with: new)
        #expect(broken != Self.answer)
        let rejection = try #require(Self.rejection(of: broken))
        #expect(rejection.contains(reason), "\(rejection)")
    }

    @Test func rejectsJsonOfTheWrongShape() {
        #expect(Self.rejection(of: "[1, 2]") == "it isn't in the expected format")
    }

    @Test func rejectsTooFewOrTooManyMoments() throws {
        let moment = "{\"timestamp\":130,\"quote\":\"q\",\"quadrant\":\"radical-candor\",\"why\":\"w\",\"pointer\":\"r\"}"
        func answer(moments: Int) -> String {
            let list = Array(repeating: moment, count: moments).joined(separator: ",")
            return """
                {"overall":{"quadrant":"radical-candor","summary":"s"},"reliability":{"level":"low","note":"n"},
                 "meetingType":"1:1","moments":[\(list)],"tips":["a","b"],"cantShow":"c"}
                """
        }
        #expect(Self.rejection(of: answer(moments: 1))?.contains("1 moments") == true)
        #expect(Self.rejection(of: answer(moments: 2)) == nil)
        #expect(Self.rejection(of: answer(moments: 5)) == nil)
        #expect(Self.rejection(of: answer(moments: 6))?.contains("6 moments") == true)
    }

    @Test func rejectsMomentsOutOfOrder() throws {
        let swapped = Self.answer
            .replacingOccurrences(of: "\"timestamp\":130", with: "\"timestamp\":TMP")
            .replacingOccurrences(of: "\"timestamp\":300", with: "\"timestamp\":130")
            .replacingOccurrences(of: "\"timestamp\":TMP", with: "\"timestamp\":300")
        #expect(Self.rejection(of: swapped) == "the moments aren't in transcript order")
    }

    @Test func acceptsThreeTips() {
        let three = Self.answer.replacingOccurrences(of: "\"tips\":[\"a\",\"b\"]", with: "\"tips\":[\"a\",\"b\",\"c\"]")
        #expect(Self.rejection(of: three) == nil)
    }

    @Test func aNullOrMissingPointerIsNoPointer() throws {
        let withNull = Self.answer.replacingOccurrences(of: "\"pointer\":\"r\"", with: "\"pointer\":null")
        let without = Self.answer.replacingOccurrences(of: ",\"pointer\":\"r\"", with: "")
        for answer in [withNull, without] {
            let feedback = try Analyst.feedback(from: answer, for: Self.meeting)
            #expect(feedback.moments.allSatisfy { $0.pointer == nil })
        }
    }

    @Test func promptAsksForAPointerOnlyWhereItHelps() {
        let prompt = Analyst.prompt(for: Self.meeting)
        #expect(prompt.contains("\"pointer\""))
        #expect(prompt.contains("only where"))
        #expect(prompt.contains("never add a \"do better\" line"))
        #expect(!prompt.contains("rewrite"))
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

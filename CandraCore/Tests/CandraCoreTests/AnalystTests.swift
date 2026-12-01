import Foundation
import Testing

@testable import CandraCore

struct AnalystTests {
    static let answer = """
        {"overall":{"quadrant":"ruinous-empathy","headline":"h","summary":"s"},
         "reliability":{"level":"low","note":"n"},"meetingType":"stand-up",
         "moments":[{"timestamp":130,"quote":"q","quadrant":"manipulative-insincerity","care":0.2,"challenge":0.3,"why":"w","pointer":"r"},
                    {"timestamp":300,"quote":"q2","quadrant":"radical-candor","care":0.8,"challenge":0.9,"why":"w","pointer":"r"}],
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
        #expect(feedback.overall.headline == "h")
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
        ("\"headline\":\"h\",", "", "overall.headline is missing"),
        ("\"headline\":\"h\"", "\"headline\":null", "overall.headline is missing"),
        ("\"headline\":\"h\"", "\"headline\":\" \"", "the headline is empty"),
        ("\"low\"", "\"very high\"", "reliability.level"),
        ("\"manipulative-insincerity\"", "\"mean\"", "moments[1].quadrant"),
        ("\"meetingType\":\"stand-up\",", "", "meetingType is missing"),
        ("\"summary\":\"s\"", "\"summary\":\" \"", "overall summary is empty"),
        ("\"note\":\"n\"", "\"note\":\"\"", "reliability note is empty"),
        ("\"meetingType\":\"stand-up\"", "\"meetingType\":\"\"", "meeting type is empty"),
        ("\"cantShow\":\"c\"", "\"cantShow\":\"\"", "can't show is empty"),
        ("\"quote\":\"q\"", "\"quote\":\"\"", "moment 1 has no quote"),
        ("\"why\":\"w\",\"pointer\":\"r\"},\n", "\"why\":\"\",\"pointer\":\"r\"},\n", "moment 1 has no reason"),
        ("\"care\":0.2,", "", "moments[1].care is missing"),
        ("\"challenge\":0.3,", "", "moments[1].challenge is missing"),
        ("\"care\":0.2", "\"care\":-0.1", "moment 1 has a care or challenge outside 0 to 1"),
        ("\"challenge\":0.3", "\"challenge\":1.01", "moment 1 has a care or challenge outside 0 to 1"),
        ("\"care\":0.2", "\"care\":0.8", "moment 1 is manipulative-insincerity, which doesn't match"),
        ("\"care\":0.2", "\"care\":0.5", "moment 1 is manipulative-insincerity, which doesn't match"),
        ("\"challenge\":0.9", "\"challenge\":0.5", "moment 2 is radical-candor, which doesn't match"),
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

    @Test("S17 a blank pointer counts as no pointer")
    func aBlankPointerCountsAsNone() throws {
        let blank = Self.answer.replacingOccurrences(of: "\"pointer\":\"r\"", with: "\"pointer\":\" \"")
        #expect(blank != Self.answer)
        let feedback = try Analyst.feedback(from: blank, for: Self.meeting)
        #expect(feedback.moments.allSatisfy { $0.pointer == nil })
    }

    @Test("S1 the AI's overall quadrant is accepted, even missing or unknown, and never used")
    func theAIsOverallQuadrantIsIgnored() throws {
        let missing = Self.answer.replacingOccurrences(of: "\"quadrant\":\"ruinous-empathy\",", with: "")
        let unknown = Self.answer.replacingOccurrences(of: "\"ruinous-empathy\"", with: "\"nice\"")
        let feedback = try Analyst.feedback(from: Self.answer, for: Self.meeting)
        #expect(try Analyst.feedback(from: missing, for: Self.meeting) == feedback)
        #expect(try Analyst.feedback(from: unknown, for: Self.meeting) == feedback)
    }

    @Test("S3 the prompt asks for a short headline that fits the moments", arguments: [AnalysisSubject.you, .them])
    func promptAsksForAHeadline(subject: AnalysisSubject) {
        let prompt = Analyst.prompt(for: Self.meeting, subject: subject)
        #expect(prompt.contains("{\"overall\":{\"headline\":"))
        #expect(prompt.contains("about 12 words at most"))
        #expect(prompt.contains("don't call a mostly harsh meeting caring"))
        #expect(!prompt.contains("\"quadrant\":\"<quadrant>\",\"summary\""))
    }

    @Test func rejectsJsonOfTheWrongShape() {
        #expect(Self.rejection(of: "[1, 2]") == "it isn't in the expected format")
    }

    @Test("S2 any number of moments from one up is accepted, and none is rejected")
    func s2AcceptsOneOrMoreMoments() throws {
        let moment = "{\"timestamp\":130,\"quote\":\"q\",\"quadrant\":\"radical-candor\",\"care\":0.8,\"challenge\":0.9,\"why\":\"w\",\"pointer\":\"r\"}"
        func answer(moments: Int) -> String {
            let list = Array(repeating: moment, count: moments).joined(separator: ",")
            return """
                {"overall":{"headline":"h","summary":"s"},"reliability":{"level":"low","note":"n"},
                 "meetingType":"1:1","moments":[\(list)],"tips":["a","b"],"cantShow":"c"}
                """
        }
        #expect(Self.rejection(of: answer(moments: 0)) == "it has no moments, and it needs at least 1")
        #expect(Self.rejection(of: answer(moments: 1)) == nil)
        #expect(Self.rejection(of: answer(moments: 6)) == nil)
        #expect(Self.rejection(of: answer(moments: 20)) == nil)
    }

    @Test("S1 the prompt asks for every coachable moment across the whole meeting", arguments: [AnalysisSubject.you, .them])
    func s1PromptAsksForEveryMomentAcrossTheMeeting(subject: AnalysisSubject) {
        let prompt = Analyst.prompt(for: Self.meeting, subject: subject)
        #expect(prompt.contains("Read the whole transcript, start to finish, before you pick any moments."))
        #expect(prompt.contains("There is no target number of moments and no balance of praise and problems to hit"))
        #expect(prompt.contains("every distinct moment worth coaching on"))
        #expect(prompt.contains("swearing, insults and dismissive remarks"))
        #expect(prompt.contains("Skip words that are only quoted or reported from someone else."))
        #expect(prompt.contains("Group repeats of the same behaviour in one stretch into one moment"))
        #expect(prompt.contains("its timestamp is the first turn of the stretch"))
        #expect(prompt.contains("Skip small talk and duplicates."))
        #expect(prompt.contains("Flag every moment that needed work, however many"))
        #expect(prompt.contains("In the summary, lead with what went well; that is tone, not a quota."))
        #expect(!prompt.contains("2 to 5"))
        #expect(!prompt.contains("Flag one or two"))
        #expect(!prompt.contains("Lead with what went well."))
    }

    @Test func promptAsksForTheirOwnSwearingWhenAnalysingThem() {
        let prompt = Analyst.prompt(for: Self.meeting, subject: .them)
        #expect(prompt.contains("swearing, insults and dismissive remarks in their own words"))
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

    @Test func acceptsCareAndChallengeAtTheEdgesOfTheirQuadrant() throws {
        let edge = Self.answer.replacingOccurrences(of: "\"care\":0.2,\"challenge\":0.3", with: "\"care\":0,\"challenge\":0")
            .replacingOccurrences(of: "\"care\":0.8,\"challenge\":0.9", with: "\"care\":1,\"challenge\":1")
        #expect(Self.rejection(of: edge) == nil)
    }

    @Test func promptAsksForCareAndChallengeAgreeingWithTheQuadrant() {
        let prompt = Analyst.prompt(for: Self.meeting)
        #expect(prompt.contains("\"care\":<0 to 1>,\"challenge\":<0 to 1>"))
        #expect(prompt.contains("must agree"))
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

    @Test func reportsNoAgentWhenNothingIsInstalled() {
        #expect(throws: AnalysisError.noAgentFound) {
            try AgentCommand.resolve(agentcmd: URL(filePath: "/nonexistent/agentcmd"), searchPath: [])
        }
    }

    @Test func reportsAnAgentcmdThatFailsInsteadOfFallingBack() throws {
        let script = FileManager.default.temporaryDirectory.appending(path: "agentcmd-\(UUID().uuidString).sh")
        try "#!/bin/sh\nexit 1\n".write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        defer { try? FileManager.default.removeItem(at: script) }
        #expect(throws: AnalysisError.agentFailed("\(script.lastPathComponent) opus gave no command to run")) {
            try AgentCommand.resolve(agentcmd: script, searchPath: [])
        }
    }

    @Test func splitsACustomCommandIntoWordsKeepingQuotesTogether() {
        #expect(AgentCommand.words(in: "pi -p --model fast") == ["pi", "-p", "--model", "fast"])
        #expect(AgentCommand.words(in: "  tool  --say \"two words\" '' ") == ["tool", "--say", "two words", ""])
    }

    @Test func aCustomCommandIsGivenByItsFullPathWhenFound() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "bin-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let tool = folder.appending(path: "mytool")
        try "#!/bin/sh\n".write(to: tool, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
        #expect(try AgentCommand.resolve(custom: "mytool -x", searchPath: [folder]) == [tool.path, "-x"])
        #expect(try AgentCommand.resolve(custom: "elsewhere -x", searchPath: [folder]) == ["elsewhere", "-x"])
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        #expect(try AgentCommand.resolve(custom: "~/bin/agent -x", searchPath: []) == ["\(home)/bin/agent", "-x"])
    }

    @Test func theSearchPathIncludesTheMiseShims() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        #expect(AgentCommand.searchDirectories.map(\.path).contains("\(home)/.local/share/mise/shims"))
    }
}

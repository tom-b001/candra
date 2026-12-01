import CandraDSL
import Testing

final class UseYourOwnAgentSpecs {
    let (hex, you, agent, machine) = worldWithMachine()

    private func aMeetingToAnalyse() async throws {
        hex.hasMeeting(on: "Thursday", at: "15:00", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring"),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership"),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "15:00")
    }

    @Test("S1 with no custom command or agentcmd, Candra uses pi from the mise shims, prompt on stdin")
    func s1() async throws {
        machine.hasNoAgents()
        machine.hasAgentInMiseShims("pi")
        try await aMeetingToAnalyse()
        await you.analyseTheMeeting()
        agent.wasInvokedAs(["pi", "-p"], receivingPromptOnStdin: true)
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
    }

    @Test("S1 claude comes before opencode and pi, run as claude -p --model opus with the prompt on stdin")
    func s1Claude() async throws {
        machine.hasAgent("pi")
        machine.hasAgent("opencode")
        machine.hasAgent("claude")
        try await aMeetingToAnalyse()
        await you.analyseTheMeeting()
        agent.wasInvokedAs(["claude", "-p", "--model", "opus"], receivingPromptOnStdin: true)
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
    }

    @Test("S1 opencode comes before pi, run as opencode run with the prompt as the last argument")
    func s1Opencode() async throws {
        machine.hasAgentInMiseShims("pi")
        machine.hasAgent("opencode")
        try await aMeetingToAnalyse()
        await you.analyseTheMeeting()
        agent.wasInvokedAs(["opencode", "run"], receivingPromptOnStdin: false)
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
    }

    @Test("S2 agentcmd comes before any CLI in automatic mode")
    func s2() async throws {
        machine.hasAgent("claude")
        machine.hasAgent("pi")
        machine.hasAgentCmd(running: "team-agent")
        try await aMeetingToAnalyse()
        await you.analyseTheMeeting()
        agent.wasInvokedAs(["team-agent"], receivingPromptOnStdin: false)
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
    }

    @Test("S3 with no agent at all, analysing says to install claude, opencode or pi or use Settings")
    func s3() async throws {
        machine.hasNoAgents()
        try await aMeetingToAnalyse()
        await you.analyseTheMeeting()
        you.areToldNoAgentWasFound()
        agent.wasNotCalled()
    }

    @Test("S4 a custom command overrides detection, and is remembered after quitting and reopening")
    func s4() async throws {
        machine.hasAgent("claude")
        machine.hasAgent("pi")
        try await aMeetingToAnalyse()
        you.setsTheAICommand(to: "pi -p --model fast")
        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "15:00")
        await you.analyseTheMeeting()
        agent.wasInvokedAs(["pi", "-p", "--model", "fast"], receivingPromptOnStdin: true)
    }

    @Test("S5 going back to automatic detects an agent again")
    func s5() async throws {
        machine.hasAgent("claude")
        machine.hasAgent("pi")
        try await aMeetingToAnalyse()
        you.setsTheAICommand(to: "pi -p --model fast")
        you.usesTheAutomaticAICommand()
        await you.analyseTheMeeting()
        agent.wasInvokedAs(["claude", "-p", "--model", "opus"], receivingPromptOnStdin: true)
    }

    @Test("S5 clearing the custom command goes back to automatic too")
    func s5Cleared() async throws {
        machine.hasAgent("claude")
        machine.hasAgent("pi")
        try await aMeetingToAnalyse()
        you.setsTheAICommand(to: "pi -p --model fast")
        you.setsTheAICommand(to: "")
        await you.analyseTheMeeting()
        agent.wasInvokedAs(["claude", "-p", "--model", "opus"], receivingPromptOnStdin: true)
    }

    @Test("S6 a custom command running pi or claude gets the prompt on stdin")
    func s6Stdin() async throws {
        machine.hasAgent("claude")
        try await aMeetingToAnalyse()
        you.setsTheAICommand(to: "claude -p --model sonnet")
        await you.analyseTheMeeting()
        agent.wasInvokedAs(["claude", "-p", "--model", "sonnet"], receivingPromptOnStdin: true)
    }

    @Test("S6 any other custom command gets the prompt as its last argument")
    func s6LastArgument() async throws {
        machine.hasAgent("opencode")
        try await aMeetingToAnalyse()
        you.setsTheAICommand(to: "opencode run --model fast")
        await you.analyseTheMeeting()
        agent.wasInvokedAs(["opencode", "run", "--model", "fast"], receivingPromptOnStdin: false)
    }
}

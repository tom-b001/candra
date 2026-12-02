import CandraCore
import CandraDriver
import Foundation
import Testing

/// A moment the AI returns, as a spec says it: `.moment(at: "02:10", quote: …, quadrant: …, why: …, pointer: …)`; leave `pointer` out for a moment with none.
public struct SaidMoment: Sendable {
    let timestamp: String
    let quote: String
    let quadrant: Quadrant
    let why: String
    let pointer: String?
    let care: Double
    let challenge: Double

    /// `care` and `challenge` (0 to 1) default to the middle of the quadrant.
    public static func moment(
        at timestamp: String, quote: String, quadrant: Quadrant, why: String, pointer: String? = nil,
        care: Double? = nil, challenge: Double? = nil
    ) -> SaidMoment {
        let middle: (care: Double, challenge: Double) =
            switch quadrant {
            case .radicalCandor: (0.75, 0.75)
            case .ruinousEmpathy: (0.75, 0.25)
            case .obnoxiousAggression: (0.25, 0.75)
            case .manipulativeInsincerity: (0.25, 0.25)
            }
        return SaidMoment(
            timestamp: timestamp, quote: quote, quadrant: quadrant, why: why, pointer: pointer,
            care: care ?? middle.care, challenge: challenge ?? middle.challenge)
    }
}

extension ShownMoment {
    public static func moment(at timestamp: String, quote: String, quadrant: Quadrant) -> ShownMoment {
        ShownMoment(timestamp: timestamp, quote: quote, quadrant: quadrant)
    }
}

extension ShownCount {
    /// `count` moments fell in `quadrant`.
    public static func moments(_ count: Int, in quadrant: Quadrant) -> ShownCount {
        ShownCount(quadrant: quadrant, count: count)
    }
}

extension Quadrant {
    fileprivate var caresMore: Bool { self == .radicalCandor || self == .ruinousEmpathy }
    fileprivate var challengesMore: Bool { self == .radicalCandor || self == .obnoxiousAggression }
}

extension ShownDot {
    public static func dot(at timestamp: String, quadrant: Quadrant) -> ShownDot {
        ShownDot(timestamp: timestamp, quadrant: quadrant)
    }
}

/// The AI that Candra asks for feedback. It never calls a real model.
public final class Agent: @unchecked Sendable {
    let fake: FakeAgentCommand?
    private var lastAnswer: [String: Any]?
    private var lastInACodeFence = false

    public init() {
        do {
            fake = try FakeAgentCommand(answer: "")
        } catch {
            fake = nil
            Issue.record("Couldn't make a fake AI: \(error)")
        }
    }

    var command: [String] { fake.map { [$0.url.path] } ?? ["/usr/bin/false"] }

    /// The AI will return a valid answer, optionally wrapped in a markdown code fence. As real models do, it also adds a made-up score.
    /// `overall` is the AI's own overall quadrant, which Candra ignores (the verdict comes from the moments).
    public func willAnswer(
        overall: Quadrant, reliability: ReliabilityLevel, meetingType: String,
        headline: String = "Kept it specific and kind", moments: [SaidMoment], tips: [String],
        inACodeFence: Bool = false, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let answer: [String: Any] = [
            "overall": ["quadrant": overall.rawValue, "headline": headline, "summary": "The transcript shows it."],
            "reliability": ["level": reliability.rawValue, "note": "Judged from the transcript alone."],
            "meetingType": meetingType,
            "moments": moments.map {
                var moment: [String: Any] = [
                    "timestamp": Self.seconds($0.timestamp), "quote": $0.quote, "quadrant": $0.quadrant.rawValue,
                    "why": $0.why, "care": $0.care, "challenge": $0.challenge,
                ]
                moment["pointer"] = $0.pointer
                return moment
            },
            "tips": tips,
            "cantShow": "Tone and body language aren't in a transcript.",
            "score": 87,
        ]
        lastAnswer = answer
        lastInACodeFence = inACodeFence
        script(answer, inACodeFence: inACodeFence, sourceLocation: sourceLocation)
    }

    /// The AI returns the answer it was last told to, except that it has no headline.
    public func willAnswerWithoutAHeadline(sourceLocation: SourceLocation = #_sourceLocation) {
        guard var answer = lastAnswer, var overall = answer["overall"] as? [String: Any] else {
            Issue.record("There is no scripted answer to change", sourceLocation: sourceLocation)
            return
        }
        overall.removeValue(forKey: "headline")
        answer["overall"] = overall
        lastAnswer = answer
        script(answer, inACodeFence: lastInACodeFence, sourceLocation: sourceLocation)
    }

    /// The AI will return a valid answer with this many moments, one a minute from 01:00, all in this quadrant at almost the same care and challenge.
    public func willAnswerWithCrowdedMoments(
        _ count: Int, in quadrant: Quadrant, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        willAnswer(
            overall: quadrant, reliability: .high, meetingType: "1:1",
            moments: (1...count).map {
                .moment(
                    at: String(format: "%02d:00", $0), quote: "Line \($0)", quadrant: quadrant, why: "Why \($0)",
                    care: quadrant.caresMore ? 0.8 + Double($0) * 0.0001 : 0.2 + Double($0) * 0.0001,
                    challenge: quadrant.challengesMore ? 0.8 + Double($0) * 0.0001 : 0.2 + Double($0) * 0.0001)
            },
            tips: ["Ask what stops them", "Agree the follow-up date"], sourceLocation: sourceLocation)
    }

    /// The AI returns the answer it was last told to, except that the moment at this time has no care or challenge.
    public func willAnswerWithoutAxes(onMomentAt timestamp: String, sourceLocation: SourceLocation = #_sourceLocation) {
        changeMoment(at: timestamp, sourceLocation: sourceLocation) {
            $0.removeValue(forKey: "care")
            $0.removeValue(forKey: "challenge")
        }
    }

    /// The AI returns the answer it was last told to, except that the moment at this time has these care and challenge values (out of range, or on the wrong side of its quadrant).
    public func willAnswerWithAxes(
        care: Double, challenge: Double, onMomentAt timestamp: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        changeMoment(at: timestamp, sourceLocation: sourceLocation) {
            $0["care"] = care
            $0["challenge"] = challenge
        }
    }

    private func changeMoment(
        at timestamp: String, sourceLocation: SourceLocation, _ change: (inout [String: Any]) -> Void
    ) {
        guard var answer = lastAnswer, var moments = answer["moments"] as? [[String: Any]],
            let index = moments.firstIndex(where: { $0["timestamp"] as? Int == Self.seconds(timestamp) })
        else {
            Issue.record("There is no scripted moment at \(timestamp) to change", sourceLocation: sourceLocation)
            return
        }
        change(&moments[index])
        answer["moments"] = moments
        lastAnswer = answer
        script(answer, inACodeFence: lastInACodeFence, sourceLocation: sourceLocation)
    }

    private func script(_ answer: [String: Any], inACodeFence: Bool, sourceLocation: SourceLocation) {
        do {
            let data = try JSONSerialization.data(withJSONObject: answer)
            let json = String(decoding: data, as: UTF8.self)
            try fake?.answer(inACodeFence ? "```json\n" + json + "\n```\n" : json)
        } catch {
            Issue.record("Couldn't script the AI: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// The AI returns this raw text.
    public func willAnswerWith(_ text: String, sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            try fake?.answer(text)
        } catch {
            Issue.record("Couldn't script the AI: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// The agent command exits with an error.
    public func willFail(saying error: String, sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            try fake?.fail(saying: error)
        } catch {
            Issue.record("Couldn't script the AI: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// The last run was started as this command (its name, then its flags) and got the prompt on stdin, or else as the last argument.
    public func wasInvokedAs(
        _ command: [String], receivingPromptOnStdin onStdin: Bool, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let name = fake?.lastName, let flags = fake?.lastFlags else {
            Issue.record("The AI was not called", sourceLocation: sourceLocation)
            return
        }
        if [name] + flags != command {
            Issue.record(
                "The AI was run as \([name] + flags), expected \(command)", sourceLocation: sourceLocation)
        }
        if fake?.lastPromptCameOnStdin != onStdin {
            Issue.record(
                "The AI got its prompt \(onStdin ? "as the last argument" : "on stdin"), expected \(onStdin ? "on stdin" : "as the last argument")",
                sourceLocation: sourceLocation)
        }
    }

    public func wasNotCalled(sourceLocation: SourceLocation = #_sourceLocation) {
        wasCalledTimes(0, sourceLocation: sourceLocation)
    }

    public func wasCalledTimes(_ times: Int, sourceLocation: SourceLocation = #_sourceLocation) {
        let called = fake?.runs ?? 0
        if called != times {
            Issue.record("The AI was called \(called) times, expected \(times)", sourceLocation: sourceLocation)
        }
    }

    /// The prompt had each of these turns: its speaker and timestamp, then its text.
    public func wasGivenTheMeeting(saying turns: [SaidTurn], sourceLocation: SourceLocation = #_sourceLocation) {
        guard let prompt = fake?.lastPrompt else {
            Issue.record("The AI was not called", sourceLocation: sourceLocation)
            return
        }
        for turn in turns {
            let found = prompt.range(of: turn.text).map {
                String(prompt[..<$0.lowerBound].suffix(40))
            }
            if found?.contains(turn.speaker) != true || found?.contains(turn.timestamp) != true {
                Issue.record(
                    "The AI wasn't given \(turn.speaker) at \(turn.timestamp) saying \"\(turn.text)\"",
                    sourceLocation: sourceLocation)
            }
        }
    }

    /// The prompt had none of these turns: no line has its speaker and timestamp with its text.
    public func wasNotGiven(_ turns: [SaidTurn], sourceLocation: SourceLocation = #_sourceLocation) {
        guard let prompt = fake?.lastPrompt else {
            Issue.record("The AI was not called", sourceLocation: sourceLocation)
            return
        }
        let lines = prompt.split(separator: "\n")
        for turn in turns {
            let given = lines.contains {
                $0.contains(turn.text) && $0.contains(turn.speaker) && $0.contains(turn.timestamp)
            }
            if given {
                Issue.record(
                    "The AI was given \(turn.speaker) at \(turn.timestamp) saying \"\(turn.text)\"",
                    sourceLocation: sourceLocation)
            }
        }
    }

    /// The prompt names the meeting with this title.
    public func wasToldTheMeetingIsTitled(_ title: String, sourceLocation: SourceLocation = #_sourceLocation) {
        guard let prompt = fake?.lastPrompt else {
            Issue.record("The AI was not called", sourceLocation: sourceLocation)
            return
        }
        let told = prompt.split(separator: "\n").map(String.init).first { $0.hasPrefix("Meeting:") }
        if told != "Meeting: \(title)" {
            Issue.record(
                "The AI was told \(told ?? "no meeting title"), expected Meeting: \(title)", sourceLocation: sourceLocation)
        }
    }

    /// The prompt says this many of your lines were left out for repeating the Them line just before.
    public func wasToldEchoesWereLeftOut(_ count: Int, sourceLocation: SourceLocation = #_sourceLocation) {
        guard let told = echoLine(sourceLocation: sourceLocation) else { return }
        let numbers = (told ?? "").split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        if numbers.first != count {
            Issue.record(
                "The AI wasn't told \(count) of your lines were left out; it was told: \(told ?? "nothing")",
                sourceLocation: sourceLocation)
        }
    }

    /// The prompt says nothing about lines left out.
    public func wasToldNoEchoesWereLeftOut(sourceLocation: SourceLocation = #_sourceLocation) {
        guard let told = echoLine(sourceLocation: sourceLocation), let line = told else { return }
        Issue.record("The AI was told lines were left out: \(line)", sourceLocation: sourceLocation)
    }

    /// The prompt's line on lines left out: nil when the AI wasn't called, .some(nil) when it has none.
    private func echoLine(sourceLocation: SourceLocation) -> String?? {
        guard let prompt = fake?.lastPrompt else {
            Issue.record("The AI was not called", sourceLocation: sourceLocation)
            return nil
        }
        return .some(prompt.split(separator: "\n").map(String.init).first { $0.hasPrefix("Left out") })
    }

    /// The prompt lists exactly these times (as seconds, the unit moments use) as the only ones a moment may use.
    public func wasToldMomentsMayOnlyBeAt(_ timestamps: [String], sourceLocation: SourceLocation = #_sourceLocation) {
        guard let prompt = fake?.lastPrompt else {
            Issue.record("The AI was not called", sourceLocation: sourceLocation)
            return
        }
        let allowed = timestamps.map { String(Self.seconds($0)) }.joined(separator: ", ")
        let lines = prompt.split(separator: "\n").map(String.init)
        let told = lines.first { $0.hasPrefix("Allowed moment timestamps") }
        if told?.hasSuffix(": " + allowed) != true {
            Issue.record(
                "The AI wasn't told moments may only be at \(allowed) seconds; its list was: \(told ?? "missing")",
                sourceLocation: sourceLocation)
        }
    }

    private static func seconds(_ timestamp: String) -> Int {
        timestamp.split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 }
    }
}

/// The machine Candra runs on: which agents are installed.
public final class Machine: @unchecked Sendable {
    let environment: AgentEnvironment

    init(agent: Agent) {
        guard let fake = agent.fake, let environment = try? AgentEnvironment(running: fake) else {
            fatalError("Couldn't make a machine for the spec")
        }
        self.environment = environment
    }

    /// Neither `agentcmd` nor `claude`, `opencode` or `pi` is installed.
    public func hasNoAgents() {}

    /// `claude`, `opencode` or `pi` is installed on the `PATH`.
    public func hasAgent(_ name: String, sourceLocation: SourceLocation = #_sourceLocation) {
        install(name, inMiseShims: false, sourceLocation: sourceLocation)
    }

    /// `claude`, `opencode` or `pi` is installed with mise, so only its shim exists.
    public func hasAgentInMiseShims(_ name: String, sourceLocation: SourceLocation = #_sourceLocation) {
        install(name, inMiseShims: true, sourceLocation: sourceLocation)
    }

    /// `agentcmd` is installed, and gives a command named `name`.
    public func hasAgentCmd(running name: String, sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            try environment.installAgentcmd(running: name)
        } catch {
            Issue.record("Couldn't install agentcmd: \(error)", sourceLocation: sourceLocation)
        }
    }

    private func install(_ name: String, inMiseShims: Bool, sourceLocation: SourceLocation) {
        do {
            try environment.install(name, inMiseShims: inMiseShims)
        } catch {
            Issue.record("Couldn't install \(name): \(error)", sourceLocation: sourceLocation)
        }
    }
}

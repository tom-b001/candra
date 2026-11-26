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

    public static func moment(at timestamp: String, quote: String, quadrant: Quadrant, why: String, pointer: String? = nil)
        -> SaidMoment
    {
        SaidMoment(timestamp: timestamp, quote: quote, quadrant: quadrant, why: why, pointer: pointer)
    }
}

extension ShownMoment {
    public static func moment(at timestamp: String, quote: String, quadrant: Quadrant) -> ShownMoment {
        ShownMoment(timestamp: timestamp, quote: quote, quadrant: quadrant)
    }
}

/// The AI that Candra asks for feedback. It never calls a real model.
public final class Agent: @unchecked Sendable {
    private let fake: FakeAgentCommand?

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
    public func willAnswer(
        overall: Quadrant, reliability: ReliabilityLevel, meetingType: String, moments: [SaidMoment], tips: [String],
        inACodeFence: Bool = false, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let answer: [String: Any] = [
            "overall": ["quadrant": overall.rawValue, "summary": "The transcript shows it."],
            "reliability": ["level": reliability.rawValue, "note": "Judged from the transcript alone."],
            "meetingType": meetingType,
            "moments": moments.map {
                var moment: [String: Any] = [
                    "timestamp": Self.seconds($0.timestamp), "quote": $0.quote, "quadrant": $0.quadrant.rawValue,
                    "why": $0.why,
                ]
                moment["pointer"] = $0.pointer
                return moment
            },
            "tips": tips,
            "cantShow": "Tone and body language aren't in a transcript.",
            "score": 87,
        ]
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

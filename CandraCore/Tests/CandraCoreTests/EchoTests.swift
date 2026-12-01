import Foundation
import Testing

@testable import CandraCore

struct EchoTests {
    @Test(
        "a line of yours that repeats Them's is an echo",
        arguments: [
            ("Can you see my slide?", "Can you see my slide?"),
            ("can you see my  slide", "Can you see my slide?"),
            ("Can you see", "Can you see my slide?"),
            ("my slide", "Can you see my slide?"),
            ("you see my", "Can you see my slide?"),
            ("propagate those specs into", "we propagate those specs into"),
            ("Yeah, the hypervisor is down", "the hypervisor is down, yeah"),
            ("Morning.", "Morning. Morning"),
            ("No.", "No, that's not what I meant."),
            ("Friday.", "Can we do Friday?"),
            ("Yeah, one second.", "Yeah, one second"),
            ("It’s fine", "it's fine?"),
        ])
    func echo(yours: String, theirs: String) {
        #expect(Echo.repeats(yours, theirs))
    }

    @Test(
        "a line of yours with its own words is not an echo",
        arguments: [
            ("Friday works for me.", "Can we do Friday?"),
            ("Yeah. I want us to agree the scope before then.", "Yeah."),
            ("Fair enough. I don't understand how yours is even parsing that file.", "Fair enough."),
            ("That's good.", "That's clear."),
            ("Yes", "Is that a yes or no?"),
            ("we did", "Then we did it again."),
            ("see my", "Can you see my slide?"),
            ("", "Can you see my slide?"),
            ("...", "Can you see my slide?"),
            ("Can you see my slide?", ""),
        ])
    func notEcho(yours: String, theirs: String) {
        #expect(!Echo.repeats(yours, theirs))
    }

    @Test func aRepeatThatStartsInThemsTurnMayRunOnIntoTheirNextTurn() {
        #expect(Echo.repeats("we have a better plan for spring", "Today we have a better", then: "plan for spring. And more."))
        #expect(!Echo.repeats("we have a better plan for spring", "Today we have a better"))
        #expect(!Echo.repeats("plan for spring", "Today we have a better", then: "plan for spring. And more."))
        #expect(
            Echo.repeats(
                "The plan is set, so it's not a big deal.", "the plan is set", then: "so it's not a a big deal so we did"))
        #expect(Echo.repeats("because you need a day to scale down", "because", then: "you need a day to scale down. Yeah"))
        #expect(
            Echo.repeats(
                "but we don't have a clear plan today so the db is shared", "We don't have a clear plan today.",
                then: "So the DB is shared by both."))
        #expect(!Echo.repeats("you need a day to scale down", "because", then: "you need a day to scale down"))
    }

    @Test(
        "a line of yours that repeats Them's with transcription slips is an echo",
        arguments: [
            ("the ABD driven plan with twelve people", "Let's review the ABC driven plan with 12 people."),
            ("we hired twenty six people", "We hired 26 people"),
            ("the code base changes", "the codebase changes"),
            ("served by the data-store team", "or served by the DataStore team"),
            ("Thanks a lot, Sam.", "Thanks a lot, Sue."),
            ("This is two.", "That is two."),
            ("pipeline.", "pipelined"),
            ("were the best case of this", "plans was a best case of this"),
        ])
    func echoWithSlips(yours: String, theirs: String) {
        #expect(Echo.repeats(yours, theirs))
    }

    @Test(
        "a short reply that reuses a word or two of Them's is not an echo",
        arguments: [
            ("12 is plenty.", "Is twelve people enough?"),
            ("Friday is too soon for the plan.", "Can we ship the ABC driven plan on Friday?"),
            ("Great, let's go.", "Great."),
            ("Yes, gladly.", "Yes, please."),
            ("I agree with the plan.", "But next, do you agree?"),
            ("Fair point. So I can't quite follow", "Fair point."),
        ])
    func notEchoWithSharedWords(yours: String, theirs: String) {
        #expect(!Echo.repeats(yours, theirs))
    }

    @Test func aGarbledRepeatOfThemsWholeTurnMayRunOnIntoTheStartOfTheirNextTurn() {
        #expect(Echo.repeats("ABD driven next steps next", "ABC driven.", then: "But next, do you"))
        #expect(!Echo.repeats("ABD driven next steps next", "ABC driven."))
        #expect(!Echo.repeats("ABD driven so we can ship it next week", "ABC driven.", then: "But next, do you"))
        #expect(!Echo.repeats("Yeah. Next steps next", "Yeah.", then: "But next, do you"))
        #expect(!Echo.repeats("Fair point. So I can't quite follow", "Fair point.", then: "Can't see the name"))
    }

    static func meeting(_ turns: [(Speaker, String)]) -> Meeting {
        Meeting(
            fileName: "m.md", title: "t", date: Date(timeIntervalSince1970: 0), duration: 600,
            turns: turns.enumerated().map { Turn(speaker: $1.0, offset: $0 * 10, text: $1.1) })
    }

    @Test func onlyYourTurnsRightAfterThemCanBeEchoes() {
        let meeting = Self.meeting([
            (.you, "Hello"),
            (.them, "Can you see my slide?"),
            (.you, "Can you see my slide?"),
            (.you, "Can you see my slide?"),
            (.them, "Yes"),
            (.them, "Yes"),
        ])
        #expect(meeting.echoes == [2])
    }

    @Test func onlyThemsTurnJustAfterCanCarryTheRepeatOn() {
        let meeting = Self.meeting([
            (.them, "Today we have a better"), (.you, "we have a better plan for spring"), (.them, "plan for spring"),
            (.them, "Today we have a better"), (.you, "we have a better plan for spring"), (.you, "plan for spring"),
        ])
        #expect(meeting.echoes == [1])
    }

    @Test func theNoteSaysHowManyLinesWereLeftOut() {
        #expect(Self.meeting([(.you, "Hi"), (.them, "Hello")]).echoNote == nil)
        #expect(
            Self.meeting([(.them, "Hi"), (.you, "Hi")]).echoNote
                == "Left out 1 of your lines that repeats what someone else just said (your mic picked up the room).")
        #expect(
            Self.meeting([(.them, "Hi"), (.you, "Hi"), (.them, "Bye"), (.you, "Bye")]).echoNote
                == "Left out 2 of your lines that repeat what someone else just said (your mic picked up the room).")
    }

    @Test func analysingThemKeepsEveryLine() {
        let meeting = Self.meeting([(.them, "Can you see my slide?"), (.you, "Can you see my slide?")])
        let prompt = Analyst.prompt(for: meeting, subject: .them)
        #expect(prompt.contains("[00:10] You: Can you see my slide?"))
        #expect(!prompt.contains("Left out"))
        #expect(Analyst.allowedTimes(in: meeting, for: .them) == [0])
    }

    @Test func analysingYouLeavesEchoesOutAndSaysHowMany() {
        let meeting = Self.meeting([
            (.them, "Can you see my slide?"), (.you, "Can you see my slide?"), (.you, "Yes, it looks good."),
        ])
        let prompt = Analyst.prompt(for: meeting, subject: .you)
        #expect(!prompt.contains("[00:10] You:"))
        #expect(prompt.contains("[00:20] You: Yes, it looks good."))
        #expect(prompt.contains("Left out of this transcript: 1 of You's lines"))
        #expect(Analyst.allowedTimes(in: meeting, for: .you) == [20])
    }
}

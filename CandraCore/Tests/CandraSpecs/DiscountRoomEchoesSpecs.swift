import CandraDSL
import Testing

final class DiscountRoomEchoesSpecs {
    let (hex, you, agent) = worldWithAgent()

    @Test("S1 You lines that repeat the Them line just before are not shown to the AI, and a moment at one is rejected")
    func s1() async throws {
        hex.hasMeeting(on: "Thursday", at: "10:00", saying: [
            .them("Can you see my slide?", at: "00:10"),
            .you("Can you see my slide?", at: "00:12"),
            .you("Yes, it looks good.", at: "00:20"),
            .them("Let's look at the numbers for the third quarter.", at: "00:30"),
            .you("the numbers for the third quarter", at: "00:33"),
            .them("Any questions?", at: "00:50"),
            .you("Why did costs go up so much?", at: "00:55"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "10:00")
        agent.willAnswer(
            overall: .radicalCandor, reliability: .medium, meetingType: "review",
            moments: [
                .moment(at: "00:12", quote: "Can you see my slide?", quadrant: .radicalCandor, why: "Checks in"),
                .moment(at: "00:55", quote: "Why did costs go up", quadrant: .radicalCandor, why: "Asks directly"),
            ],
            tips: ["Name the number", "Ask what changed"])
        await you.analyseTheMeeting()

        agent.wasNotGiven([
            .you("Can you see my slide?", at: "00:12"),
            .you("the numbers for the third quarter", at: "00:33"),
        ])
        agent.wasGivenTheMeeting(saying: [
            .them("Can you see my slide?", at: "00:10"),
            .you("Yes, it looks good.", at: "00:20"),
            .them("Let's look at the numbers for the third quarter.", at: "00:30"),
            .you("Why did costs go up so much?", at: "00:55"),
        ])
        agent.wasToldMomentsMayOnlyBeAt(["00:20", "00:55"])
        agent.wasToldEchoesWereLeftOut(2)
        you.areToldAnswerWasRejected(mentioning: "00:12")

        agent.willAnswer(
            overall: .radicalCandor, reliability: .medium, meetingType: "review",
            moments: [
                .moment(at: "00:55", quote: "Why did costs go up", quadrant: .radicalCandor, why: "Asks directly"),
            ],
            tips: ["Name the number", "Ask what changed"])
        await you.analyseTheMeeting()
        you.seeMoments([.moment(at: "00:55", quote: "Why did costs go up", quadrant: .radicalCandor)])
        you.areToldEchoesWereLeftOut(2)
        you.showsEchoedLines()
        you.seeTranscript([
            .them("Can you see my slide?", at: "00:10"),
            .you("Can you see my slide?", at: "00:12"),
            .you("Yes, it looks good.", at: "00:20"),
            .them("Let's look at the numbers for the third quarter.", at: "00:30"),
            .you("the numbers for the third quarter", at: "00:33"),
            .them("Any questions?", at: "00:50"),
            .you("Why did costs go up so much?", at: "00:55"),
        ])
        you.seeTranscriptLinesDimmed(["00:12", "00:33"])
    }

    @Test("S2 a meeting where every You line repeats the Them line just before has nothing of yours to analyse, and the AI is not called")
    func s2() async throws {
        hex.hasMeeting(on: "Thursday", at: "10:00", saying: [
            .them("Can you see my slide?", at: "00:10"),
            .you("Can you see my slide?", at: "00:12"),
            .them("Let's look at the numbers for the third quarter.", at: "00:30"),
            .you("the numbers for the third quarter", at: "00:33"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "10:00")
        await you.analyseTheMeeting()
        you.areToldNothingOfYoursToAnalyse()
        agent.wasNotCalled()
    }

    @Test("S3 in a meeting where You never repeats Them, nothing is left out")
    func s3() async throws {
        hex.hasMeeting(on: "Thursday", at: "10:00", saying: [
            .them("Can we do Friday?", at: "00:10"),
            .you("Friday works for me.", at: "00:14"),
            .them("Yeah.", at: "00:30"),
            .you("Yeah. I want us to agree the scope before then.", at: "00:32"),
            .them("Is that a yes or a no?", at: "00:40"),
            .you("Yes.", at: "00:42"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "10:00")
        agent.willAnswer(
            overall: .radicalCandor, reliability: .medium, meetingType: "1:1",
            moments: [
                .moment(at: "00:32", quote: "agree the scope", quadrant: .radicalCandor, why: "Asks directly"),
            ],
            tips: ["Name the date", "Write it down"])
        await you.analyseTheMeeting()

        agent.wasGivenTheMeeting(saying: [
            .them("Can we do Friday?", at: "00:10"),
            .you("Friday works for me.", at: "00:14"),
            .them("Yeah.", at: "00:30"),
            .you("Yeah. I want us to agree the scope before then.", at: "00:32"),
            .them("Is that a yes or a no?", at: "00:40"),
            .you("Yes.", at: "00:42"),
        ])
        agent.wasToldMomentsMayOnlyBeAt(["00:14", "00:32", "00:42"])
        agent.wasToldNoEchoesWereLeftOut()
        you.areToldNoEchoesWereLeftOut()
        you.seeNoTranscriptLinesDimmed()
    }

    @Test("S4 You lines that repeat the Them line just before with transcription slips are not shown to the AI, and a moment at one is rejected")
    func s4() async throws {
        hex.hasMeeting(on: "Thursday", at: "10:00", saying: [
            .them("Let's review the ABC driven plan with 12 people.", at: "00:10"),
            .you("the ABD driven plan with twelve people", at: "00:12"),
            .you("Who owns the budget?", at: "00:20"),
            .them("ABC driven.", at: "00:30"),
            .you("ABD driven next steps next", at: "00:32"),
            .them("But next, do you agree?", at: "00:35"),
            .you("I agree with the plan.", at: "00:40"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "10:00")
        agent.willAnswer(
            overall: .radicalCandor, reliability: .medium, meetingType: "review",
            moments: [
                .moment(at: "00:32", quote: "ABD driven next steps", quadrant: .radicalCandor, why: "Sets direction"),
                .moment(at: "00:20", quote: "Who owns the budget?", quadrant: .radicalCandor, why: "Asks directly"),
            ],
            tips: ["Name the owner", "Agree a date"])
        await you.analyseTheMeeting()

        agent.wasNotGiven([
            .you("the ABD driven plan with twelve people", at: "00:12"),
            .you("ABD driven next steps next", at: "00:32"),
        ])
        agent.wasToldMomentsMayOnlyBeAt(["00:20", "00:40"])
        agent.wasToldEchoesWereLeftOut(2)
        you.areToldAnswerWasRejected(mentioning: "00:32")
    }

    @Test("S5 in a meeting where your short replies reuse a word of Them's, nothing is left out or hidden")
    func s5() async throws {
        hex.hasMeeting(on: "Thursday", at: "10:00", saying: [
            .them("Can we ship the ABC driven plan on Friday?", at: "00:10"),
            .you("Friday is too soon for the plan.", at: "00:14"),
            .them("Is twelve people enough?", at: "00:30"),
            .you("12 is plenty.", at: "00:33"),
            .them("Great.", at: "00:40"),
            .you("Great, let's go.", at: "00:42"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "10:00")
        you.areToldNothingAboutEchoedLines()
        agent.willAnswer(
            overall: .radicalCandor, reliability: .medium, meetingType: "planning",
            moments: [
                .moment(at: "00:14", quote: "Friday is too soon", quadrant: .radicalCandor, why: "Says it plainly"),
            ],
            tips: ["Offer a date", "Say why"])
        await you.analyseTheMeeting()

        agent.wasToldMomentsMayOnlyBeAt(["00:14", "00:33", "00:42"])
        agent.wasToldNoEchoesWereLeftOut()
        you.areToldNoEchoesWereLeftOut()
    }

    @Test("S6 a meeting with echoes opens with them hidden and a line saying how many; Show reveals them dimmed")
    func s6() async throws {
        hex.hasMeeting(on: "Thursday", at: "10:00", saying: [
            .them("Can you see my slide?", at: "00:10"),
            .you("Can you see my slide?", at: "00:12"),
            .you("Yes, it looks good.", at: "00:20"),
            .them("Let's look at the numbers for the third quarter.", at: "00:30"),
            .you("the numbers for the third quarter", at: "00:33"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "10:00")

        you.areToldEchoedLinesAreHidden(2)
        you.seeTranscript([
            .them("Can you see my slide?", at: "00:10"),
            .you("Yes, it looks good.", at: "00:20"),
            .them("Let's look at the numbers for the third quarter.", at: "00:30"),
        ])

        you.showsEchoedLines()
        you.areToldEchoedLinesAreShown(2)
        you.seeTranscript([
            .them("Can you see my slide?", at: "00:10"),
            .you("Can you see my slide?", at: "00:12"),
            .you("Yes, it looks good.", at: "00:20"),
            .them("Let's look at the numbers for the third quarter.", at: "00:30"),
            .you("the numbers for the third quarter", at: "00:33"),
        ])
        you.seeTranscriptLinesDimmed(["00:12", "00:33"])

        you.hidesEchoedLines()
        you.areToldEchoedLinesAreHidden(2)
        you.seeTranscript([
            .them("Can you see my slide?", at: "00:10"),
            .you("Yes, it looks good.", at: "00:20"),
            .them("Let's look at the numbers for the third quarter.", at: "00:30"),
        ])
    }

    @Test("S7 Show or Hide holds for every meeting and is kept after quitting")
    func s7() async throws {
        hex.hasMeeting(on: "Thursday", at: "10:00", saying: [
            .them("Can you see my slide?", at: "00:10"),
            .you("Can you see my slide?", at: "00:12"),
        ])
        hex.hasMeeting(on: "Friday", at: "09:00", saying: [
            .them("Morning, all.", at: "00:05"),
            .you("Morning, all.", at: "00:06"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "10:00")
        you.showsEchoedLines()

        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Friday", at: "09:00")
        you.areToldEchoedLinesAreShown(1)
        you.seeTranscriptLinesDimmed(["00:06"])

        you.hidesEchoedLines()
        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "10:00")
        you.areToldEchoedLinesAreHidden(1)
        you.seeTranscript([.them("Can you see my slide?", at: "00:10")])
    }

    @Test("S8 a timestamp link to a hidden echo shows that line, dimmed, and scrolls to it")
    func s8() async throws {
        hex.hasMeeting(on: "Thursday", at: "10:00", saying: [
            .them("Can you see my slide?", at: "00:10"),
            .you("Can you see my slide?", at: "00:12"),
            .you("Yes, it looks good.", at: "00:20"),
            .them("Let's look at the numbers for the third quarter.", at: "00:30"),
            .you("the numbers for the third quarter", at: "00:33"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "10:00")
        agent.willAnswer(
            overall: .radicalCandor, reliability: .medium, meetingType: "review",
            moments: [
                .moment(at: "00:20", quote: "it looks good", quadrant: .radicalCandor, why: "Says so"),
            ],
            tips: ["Say more than you did at 00:12", "Ask a question"])
        await you.analyseTheMeeting()

        you.clicksTimestamp("00:12")
        you.seeTranscriptLineShown(at: "00:12")
        you.seeTranscript([
            .them("Can you see my slide?", at: "00:10"),
            .you("Can you see my slide?", at: "00:12"),
            .you("Yes, it looks good.", at: "00:20"),
            .them("Let's look at the numbers for the third quarter.", at: "00:30"),
        ])
        you.seeTranscriptLinesDimmed(["00:12"])
        you.areToldEchoedLinesAreHidden(2)
    }
}

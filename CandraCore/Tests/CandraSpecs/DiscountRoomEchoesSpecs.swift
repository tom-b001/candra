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
}

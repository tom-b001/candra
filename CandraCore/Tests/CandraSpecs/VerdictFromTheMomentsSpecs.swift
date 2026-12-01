import CandraDSL
import Testing

final class VerdictFromTheMomentsSpecs {
    let (hex, you, agent) = worldWithAgent()

    @Test("S1 the verdict comes from the moments, not from the AI's overall quadrant")
    func s1() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("I know it's been a hard week.", at: "00:10"),
            .you("We need the report by Friday.", at: "00:40"),
            .you("No pressure, whenever you can.", at: "01:10"),
            .you("Tell me what's blocking you.", at: "01:40"),
            .you("Don't worry about the numbers.", at: "02:10"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "00:10", quote: "a hard week", quadrant: .ruinousEmpathy, why: "Kind, asks nothing"),
                .moment(at: "00:40", quote: "the report by Friday", quadrant: .radicalCandor, why: "Clear ask"),
                .moment(at: "01:10", quote: "whenever you can", quadrant: .ruinousEmpathy, why: "Drops the ask"),
                .moment(at: "01:40", quote: "what's blocking you", quadrant: .radicalCandor, why: "Direct and caring"),
                .moment(at: "02:10", quote: "Don't worry", quadrant: .ruinousEmpathy, why: "Hides the problem"),
            ],
            tips: ["Keep the date", "Name the numbers"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.seeOverall(.ruinousEmpathy)
        you.seePlot(overall: .ruinousEmpathy, dots: [
            .dot(at: "00:10", quadrant: .ruinousEmpathy),
            .dot(at: "00:40", quadrant: .radicalCandor),
            .dot(at: "01:10", quadrant: .ruinousEmpathy),
            .dot(at: "01:40", quadrant: .radicalCandor),
            .dot(at: "02:10", quadrant: .ruinousEmpathy),
        ])
        you.seeMeetingMarkedAnalysed(on: "Thursday", at: "09:30", as: .ruinousEmpathy)
    }

    @Test("S5 the quadrant with the most moments is the verdict, even when the others are stronger")
    func s5() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Let's agree the scope today.", at: "00:10"),
            .you("Take all the time you need.", at: "00:40"),
            .you("Can you own the rollout?", at: "01:10"),
            .you("Don't worry if it slips.", at: "01:40"),
            .you("Send me the plan by Monday.", at: "02:10"),
        ])
        agent.willAnswer(
            overall: .ruinousEmpathy, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "00:10", quote: "agree the scope", quadrant: .radicalCandor, why: "Clear, kind",
                        care: 0.55, challenge: 0.55),
                .moment(at: "00:40", quote: "all the time you need", quadrant: .ruinousEmpathy, why: "No ask",
                        care: 0.9, challenge: 0.1),
                .moment(at: "01:10", quote: "own the rollout", quadrant: .radicalCandor, why: "Direct ask",
                        care: 0.55, challenge: 0.55),
                .moment(at: "01:40", quote: "if it slips", quadrant: .ruinousEmpathy, why: "Lets it slide",
                        care: 0.9, challenge: 0.1),
                .moment(at: "02:10", quote: "the plan by Monday", quadrant: .radicalCandor, why: "Sets a date",
                        care: 0.55, challenge: 0.55),
            ],
            tips: ["Keep the date", "Say what slipping costs"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.seeOverall(.radicalCandor)
        you.seeMeetingMarkedAnalysed(on: "Thursday", at: "09:30", as: .radicalCandor)
    }

    @Test("S2 a breakdown counts the moments in each quadrant, most first, leaving out empty quadrants")
    func s2() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Let's be honest about the delay.", at: "00:10"),
            .you("That was a stupid call.", at: "00:40"),
            .you("I'm sure it's fine.", at: "01:10"),
            .you("What do you need from me?", at: "01:40"),
            .you("Just fix it.", at: "02:10"),
            .you("Thanks for flagging it early.", at: "02:40"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "00:10", quote: "honest about the delay", quadrant: .radicalCandor, why: "Names it"),
                .moment(at: "00:40", quote: "a stupid call", quadrant: .obnoxiousAggression, why: "Insults"),
                .moment(at: "01:10", quote: "it's fine", quadrant: .manipulativeInsincerity, why: "Says nothing"),
                .moment(at: "01:40", quote: "What do you need", quadrant: .radicalCandor, why: "Offers help"),
                .moment(at: "02:10", quote: "Just fix it", quadrant: .obnoxiousAggression, why: "Curt"),
                .moment(at: "02:40", quote: "flagging it early", quadrant: .radicalCandor, why: "Specific praise"),
            ],
            tips: ["Drop the labels", "Say what you need"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.seeBreakdown([
            .moments(3, in: .radicalCandor),
            .moments(2, in: .obnoxiousAggression),
            .moments(1, in: .manipulativeInsincerity),
        ])
    }

    @Test("S3 the AI's headline for the meeting is shown")
    func s3ShowsTheHeadline() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            headline: "Pinned down the date and owned the write-up",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor, why: "Specific"),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor, why: "Takes ownership"),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.seeHeadline("Pinned down the date and owned the write-up")
    }

    @Test("S3 an answer without a headline is rejected")
    func s3RejectsAnAnswerWithoutAHeadline() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor, why: "Specific"),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor, why: "Takes ownership"),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        agent.willAnswerWithoutAHeadline()
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.areToldAnswerWasRejected(mentioning: "headline")
        you.seeNoFeedback()
    }

    @Test("S4 feedback saved before headlines loads with the computed verdict and the standard sentence")
    func s4() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("I know it's been a hard week.", at: "00:10"),
            .you("We need the report by Friday.", at: "00:40"),
            .you("No pressure, whenever you can.", at: "01:10"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "00:10", quote: "a hard week", quadrant: .ruinousEmpathy, why: "Kind, asks nothing"),
                .moment(at: "00:40", quote: "the report by Friday", quadrant: .radicalCandor, why: "Clear ask"),
                .moment(at: "01:10", quote: "whenever you can", quadrant: .ruinousEmpathy, why: "Drops the ask"),
            ],
            tips: ["Keep the date", "Name the numbers"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.feedbackWasSavedBeforeHeadlines(forMeetingOn: "Thursday", at: "09:30", withOverall: .radicalCandor)
        try await you.quitsAndReopensCandra()
        you.seeMeetingMarkedAnalysed(on: "Thursday", at: "09:30", as: .ruinousEmpathy)
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeOverall(.ruinousEmpathy)
        you.seeHeadline("You cared, but held back the challenge.")
        agent.wasCalledTimes(1)
    }
}

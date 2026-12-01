import CandraDSL
import Testing

final class DismissAMomentSpecs {
    let (hex, you, agent) = worldWithAgent()

    private func analysedMeeting() async throws {
        hex.hasMeeting(on: "Thursday", at: "10:01", saying: [
            .you("Let's be honest about the delay.", at: "00:10"),
            .you("That's a stupid plan.", at: "00:40"),
            .you("Just fix it.", at: "01:10"),
            .you("Thanks for flagging it early.", at: "01:40"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "00:10", quote: "honest about the delay", quadrant: .radicalCandor, why: "Names it"),
                .moment(at: "00:40", quote: "a stupid plan", quadrant: .obnoxiousAggression, why: "Insults"),
                .moment(at: "01:10", quote: "Just fix it", quadrant: .obnoxiousAggression, why: "Curt"),
                .moment(at: "01:40", quote: "flagging it early", quadrant: .radicalCandor, why: "Specific praise"),
            ],
            tips: ["Drop the labels", "Say what you need"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "10:01")
        await you.analyseTheMeeting()
    }

    @Test("S1 a dismissed moment leaves the list, and the verdict and breakdown are worked out without it")
    func s1() async throws {
        try await analysedMeeting()
        // Two each way: the tie goes to Obnoxious Aggression, where the moments' mean care and challenge fall.
        you.seeOverall(.obnoxiousAggression)
        you.dismissesMoment(at: "00:40")
        you.seeMoments([
            .moment(at: "00:10", quote: "honest about the delay", quadrant: .radicalCandor),
            .moment(at: "01:10", quote: "Just fix it", quadrant: .obnoxiousAggression),
            .moment(at: "01:40", quote: "flagging it early", quadrant: .radicalCandor),
        ])
        you.areToldMomentsWereDismissed(1)
        you.seeOverall(.radicalCandor)
        you.seeBreakdown([.moments(2, in: .radicalCandor), .moments(1, in: .obnoxiousAggression)])
        you.seePlot(overall: .radicalCandor, dots: [
            .dot(at: "00:10", quadrant: .radicalCandor),
            .dot(at: "01:10", quadrant: .obnoxiousAggression),
            .dot(at: "01:40", quadrant: .radicalCandor),
        ])
        you.seeMeetingMarkedAnalysed(on: "Thursday", at: "10:01", as: .radicalCandor)
    }

    @Test("S2 a dismissed moment stays dismissed after quitting and reopening Candra, and can be restored")
    func s2() async throws {
        try await analysedMeeting()
        you.dismissesMoment(at: "00:40")
        try await you.quitsAndReopensCandra()
        you.seeMeetingMarkedAnalysed(on: "Thursday", at: "10:01", as: .radicalCandor)
        you.opensMeeting(on: "Thursday", at: "10:01")
        you.areToldMomentsWereDismissed(1)
        you.seeOverall(.radicalCandor)
        you.restoresMoment(at: "00:40")
        you.seeMoments([
            .moment(at: "00:10", quote: "honest about the delay", quadrant: .radicalCandor),
            .moment(at: "00:40", quote: "a stupid plan", quadrant: .obnoxiousAggression),
            .moment(at: "01:10", quote: "Just fix it", quadrant: .obnoxiousAggression),
            .moment(at: "01:40", quote: "flagging it early", quadrant: .radicalCandor),
        ])
        you.areToldNoMomentsWereDismissed()
        you.seeOverall(.obnoxiousAggression)
        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "10:01")
        you.areToldNoMomentsWereDismissed()
        agent.wasCalledTimes(1)
    }

    @Test("S3 analysing again shows all of the new answer's moments")
    func s3() async throws {
        try await analysedMeeting()
        you.dismissesMoment(at: "00:40")
        you.dismissesMoment(at: "01:10")
        you.areToldMomentsWereDismissed(2)
        await you.analyseTheMeeting()
        you.seeMoments([
            .moment(at: "00:10", quote: "honest about the delay", quadrant: .radicalCandor),
            .moment(at: "00:40", quote: "a stupid plan", quadrant: .obnoxiousAggression),
            .moment(at: "01:10", quote: "Just fix it", quadrant: .obnoxiousAggression),
            .moment(at: "01:40", quote: "flagging it early", quadrant: .radicalCandor),
        ])
        you.areToldNoMomentsWereDismissed()
        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "10:01")
        you.areToldNoMomentsWereDismissed()
        agent.wasCalledTimes(2)
    }

    @Test("S4 with every moment dismissed there is nothing left to judge")
    func s4() async throws {
        try await analysedMeeting()
        you.dismissesMoment(at: "00:10")
        you.dismissesMoment(at: "00:40")
        you.dismissesMoment(at: "01:10")
        you.dismissesMoment(at: "01:40")
        you.seeMoments([])
        you.areToldNothingIsLeftToJudge()
        you.seeMeetingNotMarked(on: "Thursday", at: "10:01")
    }
}

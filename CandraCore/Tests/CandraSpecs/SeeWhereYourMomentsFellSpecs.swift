import CandraDSL
import Testing

final class SeeWhereYourMomentsFellSpecs {
    let (hex, you, agent) = worldWithAgent()

    private func aValidAnswer() {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "Keep it."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .ruinousEmpathy,
                        why: "Takes ownership"),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
    }

    private func analyse() async throws {
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
    }

    @Test("S20 a moment without care or challenge rejects the whole answer")
    func s20() async throws {
        aValidAnswer()
        agent.willAnswerWithoutAxes(onMomentAt: "04:30")
        try await analyse()
        you.areToldAnswerWasRejected(mentioning: "moments[2].care")
        you.seeNoFeedback()
    }

    @Test("S21 care or challenge outside 0 to 1 rejects the answer")
    func s21() async throws {
        aValidAnswer()
        agent.willAnswerWithAxes(care: 1.4, challenge: 0.8, onMomentAt: "02:10")
        try await analyse()
        you.areToldAnswerWasRejected(mentioning: "outside 0 to 1")
        you.seeNoFeedback()
    }

    @Test("S22 a quadrant that disagrees with care and challenge rejects the answer")
    func s22() async throws {
        aValidAnswer()
        agent.willAnswerWithAxes(care: 0.2, challenge: 0.8, onMomentAt: "02:10")
        try await analyse()
        you.areToldAnswerWasRejected(mentioning: "doesn't match")
        you.seeNoFeedback()
    }

    @Test("S22b a value of exactly 0.5 is on neither side, so it rejects the answer")
    func s22Half() async throws {
        aValidAnswer()
        agent.willAnswerWithAxes(care: 0.5, challenge: 0.8, onMomentAt: "02:10")
        try await analyse()
        you.areToldAnswerWasRejected(mentioning: "doesn't match")
        you.seeNoFeedback()
    }

    @Test("S23 a valid answer with care and challenge shows no number")
    func s23() async throws {
        aValidAnswer()
        try await analyse()
        you.seeNoScore()
    }

    @Test("S24 the 2x2 has a dot per moment in its quadrant, and the overall quadrant is emphasised")
    func s24() async throws {
        aValidAnswer()
        agent.willAnswerWithAxes(care: 0.9, challenge: 0.9, onMomentAt: "02:10")
        try await analyse()
        you.seePlot(overall: .radicalCandor, dots: [
            .dot(at: "02:10", quadrant: .radicalCandor),
            .dot(at: "04:30", quadrant: .ruinousEmpathy),
        ])
    }

    @Test("S25 of two moments in a quadrant, the one with more challenge sits further right")
    func s25() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring", care: 0.8, challenge: 0.9),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", care: 0.8, challenge: 0.6),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await analyse()
        you.seeMoment(at: "02:10", placedFurtherRightThanMomentAt: "04:30")
    }

    @Test("S26 clicking a moment's dot shows its line in the transcript and marks the moment")
    func s26() async throws {
        aValidAnswer()
        try await analyse()
        you.clicksDot(forMomentAt: "04:30")
        you.seeTranscriptLineShown(at: "04:30")
        you.seeMomentMarked(at: "04:30")
    }

    @Test("S1 twenty moments with near-identical care and challenge get dots that don't overlap, each in its quadrant")
    func s1() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", withYouSpeakingEveryMinute: 20)
        agent.willAnswerWithCrowdedMoments(20, in: .radicalCandor)
        try await analyse()
        you.seeNoDotsOverlapping()
        you.seeEveryDotInItsQuadrant()
    }

    @Test("S1b twenty-four moments squeezed into one quadrant still get dots that don't overlap")
    func s1b() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", withYouSpeakingEveryMinute: 24)
        agent.willAnswerWithCrowdedMoments(24, in: .radicalCandor)
        try await analyse()
        you.seeNoDotsOverlapping()
        you.seeEveryDotInItsQuadrant()
    }
}

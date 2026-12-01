import Testing

@testable import CandraCore

struct VerdictTests {
    private func feedback(_ moments: [(Quadrant, care: Double, challenge: Double)], headline: String? = nil) -> Feedback {
        Feedback(
            overall: .init(headline: headline, summary: "s"), reliability: .init(level: .high, note: "n"),
            meetingType: "1:1",
            moments: moments.enumerated().map { index, moment in
                Moment(
                    timestamp: index * 60, quote: "q", quadrant: moment.0, why: "w", care: moment.care,
                    challenge: moment.challenge)
            },
            tips: ["a", "b"], cantShow: "c")
    }

    @Test("S1 the verdict is where the mean care and mean challenge of the moments fall")
    func theVerdictIsTheMeanOfTheMoments() {
        let mostlySoft = feedback([
            (.ruinousEmpathy, 0.8, 0.2), (.ruinousEmpathy, 0.7, 0.3), (.ruinousEmpathy, 0.9, 0.1),
            (.radicalCandor, 0.8, 0.8), (.radicalCandor, 0.7, 0.9),
        ])
        #expect(mostlySoft.verdict == .ruinousEmpathy)
        #expect(feedback([(.obnoxiousAggression, 0.1, 0.9), (.radicalCandor, 0.7, 0.7)]).verdict == .obnoxiousAggression)
        #expect(feedback([(.manipulativeInsincerity, 0.2, 0.2)]).verdict == .manipulativeInsincerity)
        #expect(feedback([(.radicalCandor, 0.6, 0.6)]).verdict == .radicalCandor)
    }

    @Test("S1 a few extreme moments can outweigh more mild ones: the mean, not the count, decides")
    func theMeanNotTheCountDecides() {
        let verdict = feedback([
            (.ruinousEmpathy, 0.6, 0.45), (.ruinousEmpathy, 0.6, 0.45), (.ruinousEmpathy, 0.6, 0.45),
            (.radicalCandor, 0.9, 1.0), (.radicalCandor, 0.9, 1.0),
        ]).verdict
        #expect(verdict == .radicalCandor)
    }

    @Test("S1 a mean of exactly 0.5 counts as low")
    func exactlyHalfCountsAsLow() {
        #expect(feedback([(.ruinousEmpathy, 0.75, 0.25), (.radicalCandor, 0.75, 0.75)]).verdict == .ruinousEmpathy)
        #expect(feedback([(.obnoxiousAggression, 0.25, 0.75), (.radicalCandor, 0.75, 0.75)]).verdict == .obnoxiousAggression)
        #expect(feedback([(.ruinousEmpathy, 0.75, 0.25), (.obnoxiousAggression, 0.25, 0.75)]).verdict == .manipulativeInsincerity)
    }

    @Test("S2 the breakdown counts each quadrant with moments, most first, ties in the 2×2's order")
    func theBreakdownIsMostFirst() {
        let breakdown = feedback([
            (.manipulativeInsincerity, 0.2, 0.2), (.obnoxiousAggression, 0.2, 0.8), (.radicalCandor, 0.8, 0.8),
            (.obnoxiousAggression, 0.2, 0.8), (.manipulativeInsincerity, 0.2, 0.2), (.obnoxiousAggression, 0.2, 0.8),
        ]).breakdown
        #expect(breakdown.map(\.quadrant) == [.obnoxiousAggression, .manipulativeInsincerity, .radicalCandor])
        #expect(breakdown.map(\.count) == [3, 2, 1])
        let tied = feedback([(.manipulativeInsincerity, 0.2, 0.2), (.ruinousEmpathy, 0.8, 0.2)]).breakdown
        #expect(tied.map(\.quadrant) == [.ruinousEmpathy, .manipulativeInsincerity])
    }

    @Test("S2 the breakdown reads as counts and quadrant names, most first")
    func theBreakdownReads() {
        let text = feedback([(.ruinousEmpathy, 0.8, 0.2), (.radicalCandor, 0.8, 0.8), (.ruinousEmpathy, 0.8, 0.2)])
            .breakdownText
        #expect(text == "2 Ruinous Empathy · 1 Radical Candor")
    }

    @Test("S1 a mean a rounding error away from 0.5 still counts as exactly 0.5")
    func aRoundingErrorAboveHalfCountsAsLow() {
        let moments: [(Quadrant, care: Double, challenge: Double)] = [
            (.ruinousEmpathy, 0.8, 0.4), (.radicalCandor, 0.8, 0.8), (.ruinousEmpathy, 0.8, 0.3),
        ]
        #expect(feedback(moments).verdict == .ruinousEmpathy)
    }

    @Test("S3 the headline is the AI's line for the meeting")
    func theHeadlineIsTheAIsLine() {
        let moments: [(Quadrant, care: Double, challenge: Double)] = [(.ruinousEmpathy, 0.8, 0.2)]
        #expect(feedback(moments, headline: "Kind, but never asked for the date").headline() == "Kind, but never asked for the date")
    }

    @Test("S4 without a headline, the verdict's standard sentence is shown")
    func theHeadlineFallsBackToTheStandardSentence() {
        let moments: [(Quadrant, care: Double, challenge: Double)] = [(.ruinousEmpathy, 0.8, 0.2)]
        #expect(feedback(moments).headline() == "You cared, but held back the challenge.")
        #expect(feedback(moments).headline(for: .them) == "They cared, but held back the challenge.")
    }
}

import Testing

@testable import CandraCore

struct QuadrantPlotTests {
    private func feedback(_ moments: [Moment]) -> Feedback {
        Feedback(
            overall: .init(headline: "h", summary: "s"), reliability: .init(level: .high, note: "n"),
            meetingType: "1:1", moments: moments, tips: [], cantShow: "c")
    }

    @Test func numbersDotsInOrderAtTheirCareAndChallenge() {
        let feedback = feedback([
            Moment(timestamp: 130, quote: "a", quadrant: .radicalCandor, why: "w", care: 0.8, challenge: 0.9),
            Moment(timestamp: 270, quote: "b", quadrant: .manipulativeInsincerity, why: "w", care: 0.1, challenge: 0.3),
        ])
        let plot = QuadrantPlot(feedback)
        #expect(plot.overall == feedback.verdict)
        #expect(plot.dots.map(\.number) == [1, 2])
        #expect(plot.dots.map(\.x) == [0.9, 0.3])
        #expect(plot.dots.map(\.y) == [0.8, 0.1])
        #expect(plot.dots.map(\.quadrant) == [.radicalCandor, .manipulativeInsincerity])
        #expect(plot.dots.map(\.timestampText) == ["02:10", "04:30"])
    }

    @Test func dismissedMomentsHaveNoDotAndDontCountTowardsTheVerdict() {
        let feedback = feedback([
            Moment(timestamp: 10, quote: "a", quadrant: .obnoxiousAggression, why: "w", care: 0.2, challenge: 0.8),
            Moment(timestamp: 20, quote: "b", quadrant: .obnoxiousAggression, why: "w", care: 0.2, challenge: 0.8),
            Moment(timestamp: 30, quote: "c", quadrant: .radicalCandor, why: "w", care: 0.9, challenge: 0.8),
        ])
        #expect(QuadrantPlot(feedback).overall == .obnoxiousAggression)
        let plot = QuadrantPlot(feedback, dismissed: [0])
        #expect(plot.overall == .radicalCandor)
        #expect(plot.dots.map(\.number) == [2, 3])
        #expect(plot.dots.map(\.timestamp) == [20, 30])
    }

    @Test func pickingADotSelectsWhatPickingItsMomentSelects() {
        let moment = Moment(timestamp: 130, quote: "a", quadrant: .radicalCandor, why: "w", care: 0.8, challenge: 0.9)
        let plot = QuadrantPlot(feedback([moment]))
        #expect(plot.dots[0].selection == moment.selection)
        #expect(moment.selection == 130)
    }
}

struct QuadrantPlotNudgingTests {
    private func plot(_ moments: [(Quadrant, Double, Double)]) -> QuadrantPlot {
        QuadrantPlot(
            Feedback(
                overall: .init(headline: "h", summary: "s"), reliability: .init(level: .high, note: "n"),
                meetingType: "1:1",
                moments: moments.enumerated().map { index, moment in
                    Moment(
                        timestamp: index * 60, quote: "q\(index)", quadrant: moment.0, why: "w",
                        care: moment.1, challenge: moment.2)
                },
                tips: [], cantShow: "c"))
    }

    private func distance(_ a: QuadrantPlot.Dot, _ b: QuadrantPlot.Dot) -> Double {
        ((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)).squareRoot()
    }

    @Test func aDotCarriesItsMomentsQuote() {
        #expect(plot([(.radicalCandor, 0.8, 0.8)]).dots[0].quote == "q0")
    }

    @Test func dotsAtTheSamePlaceAreNudgedApart() {
        let dots = plot([(.radicalCandor, 0.8, 0.8), (.radicalCandor, 0.8, 0.8), (.radicalCandor, 0.8, 0.8)]).dots
        #expect(distance(dots[0], dots[1]) >= QuadrantPlot.dotSize * 0.99)
        #expect(distance(dots[0], dots[2]) >= QuadrantPlot.dotSize * 0.99)
        #expect(distance(dots[1], dots[2]) >= QuadrantPlot.dotSize * 0.99)
    }

    @Test func nudgedDotsStayWhollyInTheirQuadrant() {
        let dots = plot([(.ruinousEmpathy, 0.51, 0.49), (.ruinousEmpathy, 0.52, 0.48), (.ruinousEmpathy, 0.99, 0.01)]).dots
        let r = QuadrantPlot.dotSize / 2
        for dot in dots {
            #expect(dot.x >= r && dot.x <= 0.5 - r)
            #expect(dot.y >= 0.5 + r && dot.y <= 1 - r)
        }
        #expect(distance(dots[0], dots[1]) >= QuadrantPlot.dotSize * 0.99)
    }

    @Test func dotsThatDontOverlapAndSitInsideTheirQuadrantStayWhereTheAIPutThem() {
        let dots = plot([(.radicalCandor, 0.7, 0.8), (.obnoxiousAggression, 0.2, 0.75)]).dots
        #expect(dots.map(\.x) == [0.8, 0.75])
        #expect(dots.map(\.y) == [0.7, 0.2])
    }

    @Test func aCrowdedQuadrantKeepsEveryDotInsideItInOrderTheSameWayEachTime() {
        let moments = Array(repeating: (Quadrant.obnoxiousAggression, 0.3, 0.7), count: 20)
        let dots = plot(moments).dots
        let r = QuadrantPlot.dotSize / 2
        #expect(dots.map(\.number) == Array(1...20))
        for dot in dots {
            #expect(dot.x >= 0.5 + r && dot.x <= 1 - r)
            #expect(dot.y >= r && dot.y <= 0.5 - r)
        }
        #expect(plot(moments) == plot(moments))
    }
}

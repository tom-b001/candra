import Testing

@testable import CandraCore

struct QuadrantPlotTests {
    private func feedback(_ moments: [Moment]) -> Feedback {
        Feedback(
            overall: .init(quadrant: .ruinousEmpathy, summary: "s"), reliability: .init(level: .high, note: "n"),
            meetingType: "1:1", moments: moments, tips: [], cantShow: "c")
    }

    @Test func numbersDotsInOrderAtTheirCareAndChallenge() {
        let plot = QuadrantPlot(
            feedback([
                Moment(timestamp: 130, quote: "a", quadrant: .radicalCandor, why: "w", care: 0.8, challenge: 0.9),
                Moment(timestamp: 270, quote: "b", quadrant: .manipulativeInsincerity, why: "w", care: 0.1, challenge: 0.3),
            ]))
        #expect(plot.overall == .ruinousEmpathy)
        #expect(plot.dots.map(\.number) == [1, 2])
        #expect(plot.dots.map(\.x) == [0.8, 0.1])
        #expect(plot.dots.map(\.y) == [0.9, 0.3])
        #expect(plot.dots.map(\.quadrant) == [.radicalCandor, .manipulativeInsincerity])
        #expect(plot.dots.map(\.timestampText) == ["02:10", "04:30"])
    }

    @Test func pickingADotSelectsWhatPickingItsMomentSelects() {
        let moment = Moment(timestamp: 130, quote: "a", quadrant: .radicalCandor, why: "w", care: 0.8, challenge: 0.9)
        let plot = QuadrantPlot(feedback([moment]))
        #expect(plot.dots[0].selection == moment.selection)
        #expect(moment.selection == 130)
    }
}

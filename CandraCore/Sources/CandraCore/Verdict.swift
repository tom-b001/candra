import Foundation

extension Quadrant {
    /// The quadrant care (up) and challenge (across) place a point in. Only above 0.5 is high, so exactly 0.5 counts as low.
    static func at(care: Double, challenge: Double) -> Quadrant {
        switch (care > 0.5, challenge > 0.5) {
        case (true, true): .radicalCandor
        case (true, false): .ruinousEmpathy
        case (false, true): .obnoxiousAggression
        case (false, false): .manipulativeInsincerity
        }
    }

    /// The standard sentence for the quadrant on the two axes, Care Personally and Challenge Directly, for whoever was
    /// coached: the headline of feedback saved before headlines.
    public func sentence(for subject: AnalysisSubject = .you) -> String {
        let (who, whom) = subject == .you ? ("You", "you") : ("They", "they")
        return switch self {
        case .radicalCandor: "\(who) cared and \(whom) challenged."
        case .ruinousEmpathy: "\(who) cared, but held back the challenge."
        case .obnoxiousAggression: "\(who) challenged, but the care didn't come through."
        case .manipulativeInsincerity: "Neither the care nor the challenge came through."
        }
    }
}

extension Feedback {
    /// How many moments fell in one quadrant.
    public struct QuadrantCount: Equatable, Sendable {
        public let quadrant: Quadrant
        public let count: Int
    }

    /// The overall quadrant, worked out from the moments: their mean care and mean challenge, placed as a moment's
    /// numbers place its dot. The AI's own overall quadrant is never used.
    public var verdict: Quadrant {
        let count = Double(max(moments.count, 1))
        let care = moments.map(\.care).reduce(0, +) / count
        let challenge = moments.map(\.challenge).reduce(0, +) / count
        return .at(care: care, challenge: challenge)
    }

    /// The moments counted per quadrant: only quadrants with moments, most first, equal counts in the 2×2's order.
    public var breakdown: [QuadrantCount] {
        Quadrant.allCases
            .map { quadrant in QuadrantCount(quadrant: quadrant, count: moments.filter { $0.quadrant == quadrant }.count) }
            .filter { $0.count > 0 }
            .enumerated()
            .sorted { $0.element.count != $1.element.count ? $0.element.count > $1.element.count : $0.offset < $1.offset }
            .map(\.element)
    }

    /// The line over the feedback: the AI's headline for this meeting, or the verdict's standard sentence when there is
    /// none (feedback saved before headlines).
    public func headline(for subject: AnalysisSubject = .you) -> String {
        overall.headline ?? verdict.sentence(for: subject)
    }
}

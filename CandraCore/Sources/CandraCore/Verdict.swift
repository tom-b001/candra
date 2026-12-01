import Foundation

extension Quadrant {
    /// The quadrant a mean care (up) and mean challenge (across) fall in, to break a tie for the verdict. Only above 0.5
    /// is high, so exactly 0.5, or a rounding error away from it, counts as low.
    static func at(care: Double, challenge: Double) -> Quadrant {
        let high = 0.5 + 1e-9
        return switch (care > high, challenge > high) {
        case (true, true): .radicalCandor
        case (true, false): .ruinousEmpathy
        case (false, true): .obnoxiousAggression
        case (false, false): .manipulativeInsincerity
        }
    }

    /// The quadrant's name, as the badge and the breakdown show it.
    public var title: String {
        switch self {
        case .radicalCandor: "Radical Candor"
        case .ruinousEmpathy: "Ruinous Empathy"
        case .obnoxiousAggression: "Obnoxious Aggression"
        case .manipulativeInsincerity: "Manipulative Insincerity"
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

    /// The overall quadrant, worked out from the moments: the quadrant with the most moments. A tie for the most goes to
    /// the quadrant the moments' mean care and mean challenge fall in, if it is one of the tied; else to the first of
    /// them in the 2×2's order. The AI's own overall quadrant is never used.
    public var verdict: Quadrant {
        let top = breakdown.filter { $0.count == breakdown.first?.count }.map(\.quadrant)
        guard top.count > 1 else { return top.first ?? .manipulativeInsincerity }
        let count = Double(moments.count)
        let mean = Quadrant.at(
            care: moments.map(\.care).reduce(0, +) / count, challenge: moments.map(\.challenge).reduce(0, +) / count)
        return top.contains(mean) ? mean : top[0]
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

    /// The breakdown as the quiet line under the headline shows it: "3 Ruinous Empathy · 2 Radical Candor".
    public var breakdownText: String {
        breakdown.map { "\($0.count) \($0.quadrant.title)" }.joined(separator: " · ")
    }

    /// The line over the feedback: the AI's headline for this meeting, or the verdict's standard sentence when there is
    /// none (feedback saved before headlines).
    public func headline(for subject: AnalysisSubject = .you) -> String {
        overall.headline ?? verdict.sentence(for: subject)
    }
}

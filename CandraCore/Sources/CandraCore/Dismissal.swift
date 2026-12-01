import Foundation

extension Feedback {
    /// The feedback as judged once some moments are dismissed: only the moments still shown, so the verdict, breakdown
    /// and 2×2 are worked out without the others. `dismissed` holds places in `moments`; places not in it are ignored.
    public func without(momentsAt dismissed: Set<Int>) -> Feedback {
        guard !dismissed.isEmpty else { return self }
        return Feedback(
            overall: overall, reliability: reliability, meetingType: meetingType,
            moments: moments.indices.filter { !dismissed.contains($0) }.map { moments[$0] },
            tips: tips, cantShow: cantShow)
    }

    /// The quiet line saying how many moments are dismissed, or nil when none are: "2 dismissed".
    public static func dismissedText(_ count: Int) -> String? {
        count > 0 ? "\(count) dismissed" : nil
    }

    /// What the feedback says when every moment is dismissed.
    public static let nothingLeftToJudge =
        "Every moment is dismissed, so there's nothing left to judge. Restore one, or press Analyse again for new moments."
}

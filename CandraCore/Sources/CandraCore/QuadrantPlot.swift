import Foundation

/// The Radical Candor 2×2 for one piece of feedback: the overall quadrant and one numbered dot per moment.
/// The app draws it; where things sit is decided here.
public struct QuadrantPlot: Equatable, Sendable {
    /// One moment's dot. `x` is care and `y` is challenge, both 0 to 1 (0.5 is the centre; y grows upwards).
    public struct Dot: Equatable, Sendable {
        /// 1, 2, 3… in transcript order, matching the moment list.
        public let number: Int
        public let x: Double
        public let y: Double
        public let quadrant: Quadrant
        /// Seconds from the start of the meeting.
        public let timestamp: Int

        /// The timestamp as "mm:ss", like the moment's.
        public let timestampText: String

        /// The pick of this dot: the same as picking its moment, so the app has one selection for both.
        public var selection: Int { timestamp }
    }

    /// The quadrant shown at full strength.
    public let overall: Quadrant
    public let dots: [Dot]

    public init(_ feedback: Feedback) {
        overall = feedback.overall.quadrant
        dots = feedback.moments.enumerated().map { index, moment in
            Dot(
                number: index + 1, x: moment.care, y: moment.challenge, quadrant: moment.quadrant,
                timestamp: moment.timestamp, timestampText: moment.timestampText)
        }
    }
}

extension Moment {
    /// What picking this moment selects: its timestamp, which the transcript and the list follow.
    public var selection: Int { timestamp }
}

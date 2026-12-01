import Foundation

/// The Radical Candor 2×2 for one piece of feedback: the verdict and one numbered dot per moment.
/// The app draws it; where things sit is decided here.
public struct QuadrantPlot: Equatable, Sendable {
    /// One moment's dot. `x` is challenge and `y` is care, both 0 to 1 (0.5 is the centre; y grows upwards).
    public struct Dot: Equatable, Sendable {
        /// 1, 2, 3… in transcript order, matching the moment list (a dismissed moment keeps its number).
        public let number: Int
        public internal(set) var x: Double
        public internal(set) var y: Double
        public let quadrant: Quadrant
        /// Seconds from the start of the meeting.
        public let timestamp: Int

        /// The timestamp as "mm:ss", like the moment's.
        public let timestampText: String
        public let quote: String

        /// The pick of this dot: the same as picking its moment, so the app has one selection for both.
        public var selection: Int { timestamp }
    }

    /// A dot's diameter as a share of the plot's side. The app draws dots this size; dots closer than
    /// this are nudged apart.
    public static let dotSize = 0.1

    /// The quadrant shown at full strength: the verdict, worked out from the moments.
    public let overall: Quadrant
    public let dots: [Dot]

    /// Dismissed moments (places in `feedback.moments`) have no dot and don't count towards the verdict; the other
    /// dots keep their moments' numbers.
    public init(_ feedback: Feedback, dismissed: Set<Int> = []) {
        overall = feedback.without(momentsAt: dismissed).verdict
        dots = Self.nudged(
            feedback.moments.enumerated().filter { !dismissed.contains($0.offset) }.map { index, moment in
                Dot(
                    number: index + 1, x: moment.challenge, y: moment.care, quadrant: moment.quadrant,
                    timestamp: moment.timestamp, timestampText: moment.timestampText, quote: moment.quote)
            })
    }

    /// Keeps every dot wholly inside its quadrant, then pushes overlapping pairs apart a little at a
    /// time. Dots that don't overlap stay put. A quadrant still overlapping after that is too crowded
    /// to relax, so its dots are seated on a grid instead (as many as fit without touching).
    private static func nudged(_ dots: [Dot]) -> [Dot] {
        var dots = dots.map(keptInQuadrant)
        for _ in 0..<200 {
            var moved = false
            for i in dots.indices {
                for j in dots.indices where j > i {
                    let dx = dots[j].x - dots[i].x
                    let dy = dots[j].y - dots[i].y
                    let distance = (dx * dx + dy * dy).squareRoot()
                    guard distance < dotSize * 0.999 else { continue }
                    // Dots at the same place spread out at the golden angle, so the result is stable.
                    let angle = Double(j) * 2.399963
                    let (ux, uy) = distance > 1e-9 ? (dx / distance, dy / distance) : (cos(angle), sin(angle))
                    let push = (dotSize - distance) / 2
                    dots[i].x -= ux * push
                    dots[i].y -= uy * push
                    dots[j].x += ux * push
                    dots[j].y += uy * push
                    dots[i] = keptInQuadrant(dots[i])
                    dots[j] = keptInQuadrant(dots[j])
                    moved = true
                }
            }
            if !moved { break }
        }
        for quadrant in Quadrant.allCases where overlap(dots.filter { $0.quadrant == quadrant }) {
            dots = seatedOnGrid(dots, in: quadrant)
        }
        return dots
    }

    private static func overlap(_ dots: [Dot]) -> Bool {
        dots.indices.contains { i in
            dots.indices.contains { j in
                j > i && hypot(dots[j].x - dots[i].x, dots[j].y - dots[i].y) < dotSize * 0.999
            }
        }
    }

    /// Puts each dot of the quadrant, in number order, on the free grid seat nearest its place.
    private static func seatedOnGrid(_ dots: [Dot], in quadrant: Quadrant) -> [Dot] {
        let corner = keptInQuadrant(Dot(number: 0, x: 0, y: 0, quadrant: quadrant, timestamp: 0, timestampText: "", quote: ""))
        let far = keptInQuadrant(Dot(number: 0, x: 1, y: 1, quadrant: quadrant, timestamp: 0, timestampText: "", quote: ""))
        let columns = Int((far.x - corner.x) / dotSize + 1e-9) + 1
        let rows = Int((far.y - corner.y) / dotSize + 1e-9) + 1
        let stepX = columns > 1 ? (far.x - corner.x) / Double(columns - 1) : 0
        let stepY = rows > 1 ? (far.y - corner.y) / Double(rows - 1) : 0
        var seats = (0..<columns).flatMap { column in
            (0..<rows).map { row in (x: corner.x + Double(column) * stepX, y: corner.y + Double(row) * stepY) }
        }
        var dots = dots
        for index in dots.indices where dots[index].quadrant == quadrant {
            guard let best = seats.indices.min(by: {
                hypot(seats[$0].x - dots[index].x, seats[$0].y - dots[index].y)
                    < hypot(seats[$1].x - dots[index].x, seats[$1].y - dots[index].y)
            }) else { break }  // More dots than seats: the rest stay where nudging left them.
            dots[index].x = seats[best].x
            dots[index].y = seats[best].y
            seats.remove(at: best)
        }
        return dots
    }

    private static func keptInQuadrant(_ dot: Dot) -> Dot {
        let r = dotSize / 2
        let (moreCare, moreChallenge) =
            switch dot.quadrant {
            case .radicalCandor: (true, true)
            case .ruinousEmpathy: (true, false)
            case .obnoxiousAggression: (false, true)
            case .manipulativeInsincerity: (false, false)
            }
        var dot = dot
        dot.x = moreChallenge ? min(max(dot.x, 0.5 + r), 1 - r) : min(max(dot.x, r), 0.5 - r)
        dot.y = moreCare ? min(max(dot.y, 0.5 + r), 1 - r) : min(max(dot.y, r), 0.5 - r)
        return dot
    }
}

extension Moment {
    /// What picking this moment selects: its timestamp, which the transcript and the list follow.
    public var selection: Int { timestamp }
}

import Foundation

/// The four Radical Candor quadrants. The raw values are the contract's (`contract/feedback.md`).
public enum Quadrant: String, Codable, CaseIterable, Sendable {
    case radicalCandor = "radical-candor"
    case ruinousEmpathy = "ruinous-empathy"
    case obnoxiousAggression = "obnoxious-aggression"
    case manipulativeInsincerity = "manipulative-insincerity"
}

extension Quadrant {
    /// Whether care (up) and challenge (across) put a moment in this quadrant. Exactly 0.5 is on neither side.
    func agrees(care: Double, challenge: Double) -> Bool {
        switch self {
        case .radicalCandor: care > 0.5 && challenge > 0.5
        case .ruinousEmpathy: care > 0.5 && challenge < 0.5
        case .obnoxiousAggression: care < 0.5 && challenge > 0.5
        case .manipulativeInsincerity: care < 0.5 && challenge < 0.5
        }
    }
}

public enum ReliabilityLevel: String, Codable, CaseIterable, Sendable {
    case low, medium, high
}

/// One notable thing You said.
public struct Moment: Codable, Equatable, Sendable {
    /// Seconds from the start of the meeting.
    public let timestamp: Int
    public let quote: String
    public let quadrant: Quadrant
    public let why: String
    /// A short pointer on what to do instead; left out when there is nothing useful to say.
    public let pointer: String?
    /// Where the moment sits on the two axes, 0 to 1. They only place its dot and are never shown.
    public let care: Double
    public let challenge: Double

    public init(
        timestamp: Int, quote: String, quadrant: Quadrant, why: String, pointer: String? = nil,
        care: Double, challenge: Double
    ) {
        self.timestamp = timestamp
        self.quote = quote
        self.quadrant = quadrant
        self.why = why
        self.pointer = pointer
        self.care = care
        self.challenge = challenge
    }

    private enum CodingKeys: String, CodingKey {
        case timestamp, quote, quadrant, why, pointer, care, challenge
    }

    /// A blank (empty or whitespace) pointer counts as none.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        timestamp = try values.decode(Int.self, forKey: .timestamp)
        quote = try values.decode(String.self, forKey: .quote)
        quadrant = try values.decode(Quadrant.self, forKey: .quadrant)
        why = try values.decode(String.self, forKey: .why)
        let pointer = try values.decodeIfPresent(String.self, forKey: .pointer)
        self.pointer = pointer?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true ? nil : pointer
        care = try values.decode(Double.self, forKey: .care)
        challenge = try values.decode(Double.self, forKey: .challenge)
    }

    /// The timestamp as "mm:ss", or "h:mm:ss" from an hour up.
    public var timestampText: String { Meeting.clock(TimeInterval(timestamp)) }
}

/// The result of a candor analysis. The format is in `contract/feedback.md`. There is no score.
public struct Feedback: Codable, Equatable, Sendable {
    /// The AI's overall quadrant isn't kept: the verdict comes from the moments (`Feedback.verdict`).
    public struct Overall: Codable, Equatable, Sendable {
        /// One short line naming this meeting's pattern. Required in an answer; nil in feedback saved before headlines.
        public let headline: String?
        public let summary: String

        public init(headline: String?, summary: String) {
            self.headline = headline
            self.summary = summary
        }
    }

    public struct Reliability: Codable, Equatable, Sendable {
        public let level: ReliabilityLevel
        public let note: String

        public init(level: ReliabilityLevel, note: String) {
            self.level = level
            self.note = note
        }
    }

    public let overall: Overall
    public let reliability: Reliability
    public let meetingType: String
    public let moments: [Moment]
    public let tips: [String]
    public let cantShow: String

    public init(
        overall: Overall, reliability: Reliability, meetingType: String, moments: [Moment],
        tips: [String], cantShow: String
    ) {
        self.overall = overall
        self.reliability = reliability
        self.meetingType = meetingType
        self.moments = moments
        self.tips = tips
        self.cantShow = cantShow
    }
}

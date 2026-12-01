import Foundation

extension Meeting {
    /// The positions in `turns` of your turns that echo the room.
    public var echoes: Set<Int> { [] }

    /// The quiet line above your feedback when echoes were left out of the analysis, or nil when none were.
    public var echoNote: String? { nil }
}

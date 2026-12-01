import Foundation

/// When your microphone picks up the room, Hex labels other people's words as yours. Such a turn is an echo.
enum Echo {
    /// Whether your turn closely repeats Them's turn just before it. After lowering case and dropping punctuation and
    /// extra spaces, it does when a few of your words in a row are a stretch of Them's turn and nearly all your words
    /// are Them's (a shorter line must be the start or the end of Them's turn), or when the two share most of their
    /// words. Hex may split Them's speech into turns around yours, so a
    /// repeat that starts in Them's turn may run on into `next`, Them's turn just after. A longer line that only starts
    /// with Them's words is yours.
    static func repeats(_ yours: String, _ theirs: String, then next: String? = nil) -> Bool {
        let (you, them) = (words(in: yours), words(in: theirs))
        guard !you.isEmpty, !them.isEmpty else { return false }
        let heard = them + words(in: next ?? "")
        let yourWords = Set(you)
        if you.count < runWords {
            if them.starts(with: you) || them.reversed().starts(with: you.reversed()) { return true }
        } else {
            let stretches = Set(runs(of: runWords, in: heard, startingBefore: them.count))
            if runs(of: runWords, in: you).contains(where: stretches.contains),
                share(of: yourWords, in: Set(heard)) >= heardWords
            {
                return true
            }
        }
        let theirWords = Set(them)
        return Double(yourWords.intersection(theirWords).count) / Double(yourWords.union(theirWords).count) >= sharedWords
    }

    /// How many of your words in a row must be a stretch of Them's turn.
    private static let runWords = 3
    /// The share of your distinct words that must then be in Them's turn and the one just after.
    private static let heardWords = 0.8
    /// Otherwise, the share of the two turns' distinct words they must have in common.
    private static let sharedWords = 0.6

    private static func words(in text: String) -> [Substring] {
        text.lowercased().filter { $0 != "'" && $0 != "’" }.split { !($0.isLetter || $0.isNumber) }
    }

    /// Every `length` words in a row in `words`, starting before `limit`.
    private static func runs(of length: Int, in words: [Substring], startingBefore limit: Int = .max) -> [[Substring]] {
        guard words.count >= length else { return [] }
        return (0...min(limit - 1, words.count - length)).map { Array(words[$0..<($0 + length)]) }
    }

    /// The share of `words` that are in `other`.
    private static func share(of words: Set<Substring>, in other: Set<Substring>) -> Double {
        Double(words.intersection(other).count) / Double(words.count)
    }

    /// The positions of your turns that echo Them's turn just before them.
    static func positions(in turns: [Turn]) -> Set<Int> {
        Set(
            turns.indices.dropFirst().filter { index in
                let next = turns.indices.contains(index + 1) && turns[index + 1].speaker == .them
                    ? turns[index + 1].text : nil
                return turns[index].speaker == .you && turns[index - 1].speaker == .them
                    && repeats(turns[index].text, turns[index - 1].text, then: next)
            })
    }
}

extension Meeting {
    /// The quiet line above your feedback when echoes were left out of the analysis, or nil when none were.
    public var echoNote: String? {
        switch echoes.count {
        case 0: nil
        case 1: "Left out 1 of your lines that repeats what someone else just said (your mic picked up the room)."
        case let count:
            "Left out \(count) of your lines that repeat what someone else just said (your mic picked up the room)."
        }
    }

    /// The turns an analysis of the subject shows the AI: all of them for Them; for You, all but your echoes.
    func turnsShown(for subject: AnalysisSubject) -> [Turn] {
        switch subject {
        case .you: turns.indices.filter { !echoes.contains($0) }.map { turns[$0] }
        case .them: turns
        }
    }
}

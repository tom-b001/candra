import Foundation

/// When your microphone picks up the room, Hex labels other people's words as yours. Such a turn is an echo.
enum Echo {
    /// Whether your turn closely repeats Them's turn just before it. After lowering case and dropping punctuation and
    /// extra spaces, it does when your words appear, in order, in Them's (all of it, its start, its end or a stretch),
    /// or when the two share most of their words. Hex may split Them's speech into turns around yours, so a repeat that
    /// starts in Them's turn may run on into `next`, Them's turn just after. A longer line that only starts with Them's
    /// words is yours.
    static func repeats(_ yours: String, _ theirs: String, then next: String? = nil) -> Bool {
        let (you, them) = (words(in: yours), words(in: theirs))
        guard !you.isEmpty, !them.isEmpty else { return false }
        if startsWithin(them.count, of: them + words(in: next ?? ""), run: you) { return true }
        let (yourWords, theirWords) = (Set(you), Set(them))
        let shared = Double(yourWords.intersection(theirWords).count)
        return shared / Double(yourWords.union(theirWords).count) >= sharedWords
    }

    /// The share of the two turns' distinct words they must have in common.
    static let sharedWords = 0.6

    private static func words(in text: String) -> [Substring] {
        text.lowercased().filter { $0 != "'" && $0 != "’" }.split { !($0.isLetter || $0.isNumber) }
    }

    /// Whether `run` appears, in order, in `words`, starting in its first `limit` words.
    private static func startsWithin(_ limit: Int, of words: [Substring], run: [Substring]) -> Bool {
        guard run.count <= words.count else { return false }
        return (0...min(limit - 1, words.count - run.count)).contains {
            words[$0..<($0 + run.count)].elementsEqual(run)
        }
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

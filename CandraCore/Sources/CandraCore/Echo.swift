import Foundation

/// When your microphone picks up the room, Hex labels other people's words as yours. Such a turn is an echo.
enum Echo {
    /// Whether your turn closely repeats Them's turn just before it. After lowering case, dropping punctuation and
    /// extra spaces, and writing numbers as digits, it does when:
    /// - a few of your words in a row are a stretch of Them's turn and nearly all your words are Them's (a shorter
    ///   line must be the start or the end of Them's turn, allowing a slip in a word), or the two share most of their
    ///   words;
    /// - or your words line up with a stretch of Them's words with only a few slips: a word with a letter or two
    ///   wrong, two words heard as one or one as two, a word missed or added;
    /// - or your line starts with all of Them's turn and goes on with a few words that Them's turn just after starts
    ///   with.
    ///
    /// Hex may split Them's speech into turns around yours, so a repeat that starts in Them's turn may run on into
    /// `next`, Them's turn just after. A longer line that only starts with Them's words is yours.
    static func repeats(_ yours: String, _ theirs: String, then next: String? = nil) -> Bool {
        let (you, them) = (words(in: yours), words(in: theirs))
        guard !you.isEmpty, !them.isEmpty else { return false }
        let after = words(in: next ?? "")
        let heard = them + after
        let yourWords = Set(you)
        if you.count < runWords {
            if matches(you, them.prefix(you.count)) || matches(you, them.suffix(you.count)) { return true }
        } else {
            let stretches = Set(runs(of: runWords, in: heard, startingBefore: them.count))
            if runs(of: runWords, in: you).contains(where: stretches.contains),
                share(of: yourWords, in: Set(heard)) >= heardWords
            {
                return true
            }
            if slips(aligning: you, with: heard, startingBefore: them.count) <= you.count / wordsPerSlip { return true }
            if runsOn(you, after: them, into: after) { return true }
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
    /// Lining up with Them's words allows one slip for every this many of your words.
    private static let wordsPerSlip = 3
    /// The most words your line may go on with after all of Them's turn, and how many of the start of Them's next
    /// turn they are looked for in.
    private static let runOnWords = 4
    private static let nextStartWords = 6

    private static func words(in text: String) -> [Substring] {
        digits(text.lowercased().filter { $0 != "'" && $0 != "’" }.split { !($0.isLetter || $0.isNumber) })
    }

    /// The words with numbers written as words ("twelve", "twenty six") as digits ("12", "26").
    private static func digits(_ words: [Substring]) -> [Substring] {
        var result: [Substring] = []
        var index = words.startIndex
        while index < words.endIndex {
            let word = String(words[index])
            if let tens = tens[word], index + 1 < words.endIndex, let unit = units[String(words[index + 1])], unit < 10,
                unit > 0
            {
                result.append(Substring(String(tens + unit)))
                index += 2
                continue
            }
            result.append((units[word] ?? tens[word]).map { Substring(String($0)) } ?? words[index])
            index += 1
        }
        return result
    }

    private static let units: [String: Int] = Dictionary(
        uniqueKeysWithValues: [
            "zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
            "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen",
        ].enumerated().map { ($1, $0) })
    private static let tens: [String: Int] = [
        "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90,
    ]

    /// Whether two words are the same allowing a slip: one letter wrong, added or missed in a word of three letters or
    /// more, or up to two in a word of six or more.
    static func same(_ a: Substring, _ b: Substring) -> Bool {
        if a == b { return true }
        let shorter = min(a.count, b.count)
        guard shorter >= 3, !a.allSatisfy(\.isNumber), !b.allSatisfy(\.isNumber) else { return false }
        return distance(Array(a), Array(b), atMost: shorter >= 6 ? 2 : 1)
    }

    /// Whether `a` turns into `b` with at most `limit` letters changed, added or missed.
    private static func distance(_ a: [Character], _ b: [Character], atMost limit: Int) -> Bool {
        guard abs(a.count - b.count) <= limit else { return false }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            guard current.min()! <= limit else { return false }
            previous = current
        }
        return previous[b.count] <= limit
    }

    /// Whether two runs of words are the same, word for word, allowing slips in words.
    private static func matches(_ a: [Substring], _ b: ArraySlice<Substring>) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy(same)
    }

    /// The fewest slips with which your words line up with a stretch of `heard` that starts before `limit`: a word
    /// that doesn't match, one of your words that isn't heard or a heard word you don't have each count one; a word
    /// heard as two ("open spec" / "openspec") counts none.
    private static func slips(aligning you: [Substring], with heard: [Substring], startingBefore limit: Int) -> Int {
        let allowed = you.count / wordsPerSlip
        var best = Int.max
        // A stretch starts at a heard word that matches one of your first few words (the ones before it are slips).
        for start in 0..<min(limit, heard.count) where you.prefix(allowed + 1).contains(where: { same($0, heard[start]) }) {
            let stretch = Array(heard[start...])
            // cost[i][j]: slips lining up your first i words with the stretch's first j.
            var cost = Array(repeating: Array(repeating: Int.max / 2, count: stretch.count + 1), count: you.count + 1)
            for j in 0...stretch.count { cost[0][j] = j }
            for i in 1...you.count {
                cost[i][0] = i
                for j in 1...stretch.count {
                    var c = min(cost[i - 1][j] + 1, cost[i][j - 1] + 1)
                    c = min(c, cost[i - 1][j - 1] + (same(you[i - 1], stretch[j - 1]) ? 0 : 1))
                    if j >= 2, you[i - 1] == stretch[j - 2] + stretch[j - 1] { c = min(c, cost[i - 1][j - 2]) }
                    if i >= 2, you[i - 2] + you[i - 1] == stretch[j - 1] { c = min(c, cost[i - 2][j - 1]) }
                    cost[i][j] = c
                }
            }
            best = min(best, cost[you.count].min()!)
            if best == 0 { break }
        }
        return best
    }

    /// Whether your line is all of Them's turn (two words or more), then a few words, half of which the start of Them's
    /// next turn has: Hex heard the start of that turn differently in your mic.
    private static func runsOn(_ you: [Substring], after them: [Substring], into next: [Substring]) -> Bool {
        guard them.count >= 2, matches(Array(you.prefix(them.count)), them[...]) else { return false }
        let rest = Set(you.dropFirst(them.count))
        guard (1...runOnWords).contains(you.count - them.count) else { return false }
        let start = next.prefix(nextStartWords)
        return Double(rest.filter { word in start.contains { same(word, $0) } }.count) / Double(rest.count) >= 0.5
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
    /// The quiet line at the top of the transcript when the meeting has echoes: how many, and Show or Hide.
    public struct EchoBar: Equatable, Sendable {
        public let text: String
        public let button: String
    }

    /// The quiet line at the top of the transcript, or nil when the meeting has no echoes.
    public func echoBar(showingEchoes: Bool) -> EchoBar? {
        guard !echoes.isEmpty else { return nil }
        let lines = "\(echoes.count.formatted()) echoed line\(echoes.count == 1 ? "" : "s")"
        return showingEchoes ? EchoBar(text: "\(lines) shown", button: "Hide") : EchoBar(text: "\(lines) hidden", button: "Show")
    }

    /// The positions of the turns the transcript shows: every one, or all but your echoes while they're hidden. A line
    /// jumped to (`revealing`) is shown even if it is a hidden echo.
    public func shownTurns(showingEchoes: Bool, revealing jumped: Int? = nil) -> [Int] {
        showingEchoes || echoes.isEmpty ? Array(turns.indices) : turns.indices.filter { !echoes.contains($0) || $0 == jumped }
    }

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

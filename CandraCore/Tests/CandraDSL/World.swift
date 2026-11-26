import CandraDriver
import Foundation
import Testing

/// The world a spec runs in: Hex's folder of transcripts, and you, using Candra.
public func world() -> (Hex, You) {
    let hex = Hex()
    return (hex, You(hex: hex))
}

/// Hex, the app that records meetings and saves their transcripts.
public final class Hex: @unchecked Sendable {
    let folder = HexFolder()

    public func hasNoMeetings(sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            try folder.create()
        } catch {
            Issue.record("Couldn't make an empty Hex folder: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// Hex has saved a transcript. `on` is a weekday of one fixed week; `at` is "HH:mm".
    public func hasMeeting(
        on day: String,
        at time: String,
        lasting duration: String = "30:00",
        titled title: String = "Meeting",
        saying turns: [SaidTurn]? = nil,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        do {
            try folder.saveTranscript(
                date: try Week.date(on: day, at: time), duration: duration, title: title, turns: turns)
        } catch {
            Issue.record("Couldn't save a Hex transcript: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// A file in the Hex folder that isn't a Hex transcript.
    public func hasOtherFile(named name: String, sourceLocation: SourceLocation = #_sourceLocation) {
        do {
            try folder.saveFile(named: name, text: Self.notes(forFileNamed: name))
        } catch {
            Issue.record("Couldn't save \(name): \(error)", sourceLocation: sourceLocation)
        }
    }

    /// Markdown notes have no Hex header; any other file type holds a valid transcript, so only
    /// its type keeps it out of the list.
    private static func notes(forFileNamed name: String) -> String {
        name.hasSuffix(".md")
            ? "# Notes\n\nJust some notes.\n"
            : "# Meeting\n\n- **Date:** Monday, November 23, 2026, 8:00 AM\n- **Duration:** 10:00\n"
    }

    /// Nothing creates the folder until Hex saves into it, so there's nothing to do.
    public func folderIsMissing() {}

    /// Hex saves a transcript while Candra is open.
    public func savesMeeting(
        on day: String, at time: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        hasMeeting(on: day, at: time, sourceLocation: sourceLocation)
    }
}

/// You, the person using Candra.
public final class You: @unchecked Sendable {
    private let hex: Hex
    private var candra: CandraApp?

    init(hex: Hex) {
        self.hex = hex
    }

    public func openCandra() async throws {
        let app = CandraApp(hexFolder: hex.folder.url)
        try await app.open()
        candra = app
    }

    public func seeNoMeetings(sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        if let message = candra.message {
            Issue.record("You were told: \(message)", sourceLocation: sourceLocation)
        }
        if !candra.listed.isEmpty {
            Issue.record(
                "You see meetings: \(candra.listedMeetings.joined(separator: ", "))",
                sourceLocation: sourceLocation
            )
        }
    }

    /// The listed meetings, in order, as "Thursday 15:00".
    public func seeMeetings(_ expected: [String], sourceLocation: SourceLocation = #_sourceLocation) async {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        let shown = { candra.listed.map { "\($0.day) \($0.time)" } }
        await candra.wait { shown() == expected }
        if shown() != expected {
            Issue.record(
                "You see \(shown()), expected \(expected)", sourceLocation: sourceLocation)
        }
    }

    /// One meeting's details as shown.
    public func seeMeeting(
        on day: String,
        at time: String,
        lasting duration: String,
        titled title: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        let expected = ListedMeeting(day: day, time: time, duration: duration, title: title)
        if !candra.listed.contains(expected) {
            Issue.record(
                "You see \(candra.listed), expected \(expected)", sourceLocation: sourceLocation)
        }
    }

    /// You pick a meeting in the list.
    public func opensMeeting(
        on day: String, at time: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        do {
            try candra.openMeeting(day: day, time: time)
        } catch {
            Issue.record("You couldn't open the meeting: \(error)", sourceLocation: sourceLocation)
        }
    }

    /// The opened meeting's header as shown.
    public func seeOpenMeeting(
        on day: String,
        at time: String,
        lasting duration: String,
        titled title: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let expected = ListedMeeting(day: day, time: time, duration: duration, title: title)
        if candra?.opened != expected {
            Issue.record(
                "You see \(String(describing: candra?.opened)), expected \(expected)",
                sourceLocation: sourceLocation)
        }
    }

    /// The opened meeting's turns, in order, as shown.
    public func seeTranscript(_ expected: [SaidTurn], sourceLocation: SourceLocation = #_sourceLocation) {
        let shown = candra?.transcript ?? []
        let expected = expected.map {
            ShownTurn(speaker: $0.speaker, timestamp: $0.timestamp, text: $0.text)
        }
        if shown != expected {
            Issue.record("You see \(shown), expected \(expected)", sourceLocation: sourceLocation)
        }
    }

    /// The opened meeting says nothing was said.
    public func seeNothingWasSaid(sourceLocation: SourceLocation = #_sourceLocation) {
        let message = candra?.emptyTranscriptMessage
        if message != "Nothing was said in this meeting" {
            Issue.record(
                "You were told \(message ?? "nothing"), expected nothing was said in this meeting",
                sourceLocation: sourceLocation)
        }
        if let turns = candra?.transcript, !turns.isEmpty {
            Issue.record("You see turns: \(turns)", sourceLocation: sourceLocation)
        }
    }

    public func areToldHexFolderIsMissing(sourceLocation: SourceLocation = #_sourceLocation) {
        guard let candra else {
            Issue.record("You haven't opened Candra", sourceLocation: sourceLocation)
            return
        }
        let path = hex.folder.url.path
        let message = candra.message ?? ""
        if !message.contains("Hex folder") || !message.contains(path) {
            Issue.record(
                "You were told \(candra.message ?? "nothing"), expected the Hex folder is missing at \(path)",
                sourceLocation: sourceLocation
            )
        }
    }
}

/// One fixed week (Monday 23 to Sunday 29 November 2026) that specs name days from.
enum Week {
    struct UnknownDay: Error { let name: String }

    static func date(on day: String, at time: String) throws -> Date {
        let days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
        guard let index = days.firstIndex(of: day) else { throw UnknownDay(name: day) }
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { throw UnknownDay(name: time) }
        var components = DateComponents(year: 2026, month: 11, day: 23 + index)
        components.hour = parts[0]
        components.minute = parts[1]
        return Calendar.current.date(from: components)!
    }
}

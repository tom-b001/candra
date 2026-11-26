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
        if !candra.listedMeetings.isEmpty {
            Issue.record(
                "You see meetings: \(candra.listedMeetings.joined(separator: ", "))",
                sourceLocation: sourceLocation
            )
        }
    }
}

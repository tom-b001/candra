import Foundation
import Testing

@testable import CandraCore

struct TitleStoreTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "titles-\(UUID().uuidString)")
    var store: TitleStore { TitleStore(folder: folder) }

    @Test func keepsNamesByTranscriptFileNameInOneFile() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try store.set("One", for: "a.md")
        try store.set("Two", for: "b.md")
        #expect(store.titles() == ["a.md": "One", "b.md": "Two"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["titles.json"])
    }

    @Test func aBlankNameOrNilRemovesTheNameAndTheLastRemovalTheFile() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try store.set("One", for: "a.md")
        try store.set("Two", for: "b.md")
        try store.set("  \n", for: "a.md")
        #expect(store.titles() == ["b.md": "Two"])
        try store.set(nil, for: "b.md")
        #expect(store.titles().isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    @Test func trimsTheName() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try store.set("  Weekly  ", for: "a.md")
        #expect(store.titles()["a.md"] == "Weekly")
    }

    @Test func aDamagedFileCountsAsNoNames() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "{ nope".write(to: folder.appending(path: "titles.json"), atomically: true, encoding: .utf8)
        #expect(store.titles().isEmpty)
    }

    @Test func aRenameNeverOverwritesAnUnreadableFile() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "titles.json")
        try "{ nope".write(to: file, atomically: true, encoding: .utf8)
        #expect(throws: (any Error).self) { try store.set("One", for: "a.md") }
        #expect(throws: (any Error).self) { try store.set("", for: "a.md") }
        #expect(try String(contentsOf: file, encoding: .utf8) == "{ nope")
    }

    @Test func lineBreaksInANameBecomeSpaces() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try store.set("Weekly\n1:1", for: "a.md")
        #expect(store.titles()["a.md"] == "Weekly 1:1")
    }

    @Test func theLibraryListsAndOpensMeetingsUnderTheirNamesWithoutTouchingTheHexFolder() throws {
        let hex = FileManager.default.temporaryDirectory.appending(path: "hex-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: hex, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
            try? FileManager.default.removeItem(at: hex)
        }
        let text = """
            # Meeting

            - **Date:** Monday, November 23, 2026, 8:00 AM
            - **Duration:** 10:00

            ## Transcript

            **You** · 00:05
            Hello
            """
        try text.write(to: hex.appending(path: "a.md"), atomically: true, encoding: .utf8)
        try store.set("Planning", for: "a.md")
        let library = MeetingLibrary(folder: hex, titles: store)
        #expect(try library.meetings().map(\.title) == ["Planning"])
        let opened = try library.meeting(fileName: "a.md")
        #expect(opened.title == "Planning")
        #expect(opened.turns.count == 1)
        #expect(try MeetingLibrary(folder: hex).meetings().map(\.title) == ["Meeting"])
        #expect(try String(contentsOf: hex.appending(path: "a.md"), encoding: .utf8) == text)
        #expect(Analyst.prompt(for: opened).contains("Meeting: Planning\n"))
    }
}

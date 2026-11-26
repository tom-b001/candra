import CandraCore
import Foundation
import Testing

struct MeetingLibraryTests {
    @Test func listsTheMarkdownFilesInTheFolder() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data().write(to: folder.appending(path: "a.md"))
        try Data().write(to: folder.appending(path: "b.txt"))

        let meetings = try MeetingLibrary(folder: folder).meetings()

        #expect(meetings == [Meeting(fileName: "a.md")])
    }

    @Test func throwsWhenTheFolderIsMissing() {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        #expect(throws: (any Error).self) { try MeetingLibrary(folder: folder).meetings() }
    }
}

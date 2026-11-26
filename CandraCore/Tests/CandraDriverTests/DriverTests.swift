import CandraDriver
import Foundation
import Testing

struct FakeAgentCommandTests {
    @Test func printsItsCannedAnswerAndRecordsThePrompt() throws {
        let fake = try FakeAgentCommand(answer: #"{"overall":"Radical Candor"}"#)
        let process = Process()
        process.executableURL = fake.url
        process.arguments = ["opus"]
        let stdin = Pipe()
        let stdout = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout

        try process.run()
        stdin.fileHandleForWriting.write(Data("Judge this meeting".utf8))
        try stdin.fileHandleForWriting.close()
        let output = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        #expect(process.terminationStatus == 0)
        #expect(String(decoding: output, as: UTF8.self) == #"{"overall":"Radical Candor"}"#)
        #expect(fake.lastPrompt == "Judge this meeting")
        #expect(fake.lastArguments == ["opus"])
    }

    @Test func removesItsFolderWhenReleased() throws {
        var fake: FakeAgentCommand? = try FakeAgentCommand(answer: "")
        let url = try #require(fake?.url)
        fake = nil
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}

struct HexFolderTests {
    @Test func removesOnlyItsOwnFolderWhenReleased() throws {
        var hex: HexFolder? = HexFolder()
        try hex?.create()
        let url = try #require(hex?.url)
        let parent = url.deletingLastPathComponent()
        hex = nil
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(FileManager.default.fileExists(atPath: parent.path))
    }
}

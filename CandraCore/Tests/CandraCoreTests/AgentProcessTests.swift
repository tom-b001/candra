import Foundation
import Testing

@testable import CandraCore

struct AgentProcessTests {
    @Test("S1 many agents run at once that each read the whole prompt all finish promptly")
    func s1ConcurrentAgentsReadingStdinAllFinish() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "agents-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        // Named `claude` so the prompt goes in on stdin; it answers only once stdin closes, and
        // pauses first so every run is in flight at once.
        let agent = folder.appending(path: "claude")
        try "#!/bin/sh\nsleep 0.3\ncat\n".write(to: agent, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: agent.path)

        // Far more runs than the system's shared pool of worker threads (64) can hold at once.
        let prompts = (1...100).map { "prompt \($0)" }
        let answers = Answers()
        let runs = Task {
            try await withThrowingTaskGroup(of: String.self) { group in
                for prompt in prompts {
                    group.addTask { try await AgentProcess(command: [agent.path]).run(prompt: prompt) }
                }
                for try await answer in group { await answers.add(answer) }
            }
        }
        let started = Date()
        while await answers.count < prompts.count, Date().timeIntervalSince(started) < 10 {
            try await Task.sleep(for: .milliseconds(50))
        }
        runs.cancel()

        let finished = await answers.all
        #expect(finished.count == prompts.count, "only \(finished.count) of \(prompts.count) agents finished in 10s")
        #expect(Set(finished) == Set(prompts))
        #expect(Date().timeIntervalSince(started) < 5)
    }
}

private actor Answers {
    private(set) var all: [String] = []
    var count: Int { all.count }
    func add(_ answer: String) { all.append(answer) }
}

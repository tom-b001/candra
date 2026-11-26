import Foundation

/// A stand-in for `~/.config/agents/bin/agentcmd`: an executable that records the prompt it is
/// given on stdin and prints a canned answer, so specs never call a real model.
public final class FakeAgentCommand: @unchecked Sendable {
    public let url: URL
    private let folder: URL

    public init(answer: String) throws {
        folder = FileManager.default.temporaryDirectory
            .appending(path: "CandraFakeAgent-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try answer.write(to: folder.appending(path: "answer"), atomically: true, encoding: .utf8)

        url = folder.appending(path: "agentcmd")
        let script = """
            #!/bin/sh
            here=$(dirname "$0")
            printf '%s\\n' "$@" > "$here/arguments"
            cat > "$here/prompt"
            cat "$here/answer"
            """
        try script.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The prompt from the last run, or nil if it hasn't run.
    public var lastPrompt: String? {
        try? String(contentsOf: folder.appending(path: "prompt"), encoding: .utf8)
    }

    /// The arguments from the last run, or nil if it hasn't run.
    public var lastArguments: [String]? {
        (try? String(contentsOf: folder.appending(path: "arguments"), encoding: .utf8))
            .map { $0.split(separator: "\n").map(String.init) }
    }
}

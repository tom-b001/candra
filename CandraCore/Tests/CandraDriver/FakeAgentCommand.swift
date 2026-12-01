import Foundation

/// A stand-in for `~/.config/agents/bin/agentcmd`: an executable that records the prompt it is
/// given (as the last argument, or on stdin) and prints a canned answer or fails with an error,
/// so specs never call a real model.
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
            echo run >> "$here/runs"
            printf '%s' "${CANDRA_FAKE_NAME:-$(basename "$0")}" > "$here/name"
            printf '%s\\n' "$@" > "$here/arguments"
            echo $# > "$here/argc"
            for last; do :; done
            printf '%s' "$last" > "$here/last"
            cat > "$here/prompt"
            if [ -f "$here/error" ]; then cat "$here/error" >&2; exit 1; fi
            cat "$here/answer"
            """
        try script.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    /// What the next runs print.
    public func answer(_ text: String) throws {
        try? FileManager.default.removeItem(at: folder.appending(path: "error"))
        try text.write(to: folder.appending(path: "answer"), atomically: true, encoding: .utf8)
    }

    /// The next runs print this on stderr and exit with an error.
    public func fail(saying error: String) throws {
        try error.write(to: folder.appending(path: "error"), atomically: true, encoding: .utf8)
    }

    /// How many times the command has run.
    public var runs: Int {
        (try? String(contentsOf: folder.appending(path: "runs"), encoding: .utf8))
            .map { $0.split(separator: "\n").count } ?? 0
    }

    /// The prompt from the last run: what came on stdin, else the last argument. Nil if it hasn't run.
    public var lastPrompt: String? {
        guard runs > 0 else { return nil }
        let stdin = try? String(contentsOf: folder.appending(path: "prompt"), encoding: .utf8)
        if let stdin, !stdin.isEmpty { return stdin }
        return try? String(contentsOf: folder.appending(path: "last"), encoding: .utf8)
    }

    /// The name the last run was started under (`claude`, `pi`…), or nil if it hasn't run.
    public var lastName: String? {
        runs > 0 ? try? String(contentsOf: folder.appending(path: "name"), encoding: .utf8) : nil
    }

    /// Whether the last run was given its prompt on stdin.
    public var lastPromptCameOnStdin: Bool {
        guard runs > 0 else { return false }
        let stdin = try? String(contentsOf: folder.appending(path: "prompt"), encoding: .utf8)
        return stdin?.isEmpty == false
    }

    /// The flags from the last run: its arguments, less the prompt when that came as the last argument.
    public var lastFlags: [String]? {
        guard let arguments = lastArguments,
            let count = (try? String(contentsOf: folder.appending(path: "argc"), encoding: .utf8))
                .flatMap({ Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) })
        else { return nil }
        return lastPromptCameOnStdin ? Array(arguments.prefix(count)) : Array(arguments.prefix(max(count - 1, 0)))
    }

    /// The arguments from the last run, or nil if it hasn't run.
    public var lastArguments: [String]? {
        (try? String(contentsOf: folder.appending(path: "arguments"), encoding: .utf8))
            .map { $0.split(separator: "\n").map(String.init) }
    }
}

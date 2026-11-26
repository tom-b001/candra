import Foundation

/// Runs an agent command to completion: the prompt goes in as the last argument, or on stdin
/// when the command is `claude`. Cancelling the task stops the process.
struct AgentProcess: Sendable {
    let command: [String]

    /// The error line, or the output, of a failed run.
    struct Failure: Error {
        let message: String
    }

    func run(prompt: String) async throws -> String {
        signal(SIGPIPE, SIG_IGN)
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/env")
        let sendsOnStdin = URL(filePath: command.first ?? "").lastPathComponent == "claude"
        process.arguments = sendsOnStdin ? command : command + [prompt]
        process.environment = Self.environment()
        let stdin = Pipe(), stdout = Pipe(), stderr = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr

        let cancellation = Cancellation(process)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global().async {
                    do {
                        try process.run()
                    } catch {
                        continuation.resume(throwing: Failure(message: error.localizedDescription))
                        return
                    }
                    cancellation.started()
                    let errors = DrainedPipe(stderr)
                    if sendsOnStdin {
                        DispatchQueue.global().async {
                            try? stdin.fileHandleForWriting.write(contentsOf: Data(prompt.utf8))
                            try? stdin.fileHandleForWriting.close()
                        }
                    } else {
                        try? stdin.fileHandleForWriting.close()
                    }
                    let output = stdout.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    let errorText = errors.finish()
                    if process.terminationStatus == 0 {
                        continuation.resume(returning: String(decoding: output, as: UTF8.self))
                    } else {
                        let error = Self.lastLine(of: errorText) ?? Self.lastLine(of: String(decoding: output, as: UTF8.self))
                        continuation.resume(
                            throwing: Failure(message: error ?? "the agent exited with status \(process.terminationStatus)"))
                    }
                }
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    private static func lastLine(of text: String) -> String? {
        text.split(whereSeparator: \.isNewline).last
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .flatMap { $0.isEmpty ? nil : $0 }
    }

    /// A Dock-launched app has a short PATH, so add where the agent tools usually live.
    private static func environment() -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let extra = ["\(home)/.local/bin", "\(home)/.opencode/bin", "/opt/homebrew/bin", "/usr/local/bin"]
        environment["PATH"] = ([environment["PATH"] ?? "/usr/bin:/bin"] + extra).joined(separator: ":")
        return environment
    }
}

/// Reads a pipe on its own thread so a chatty process never blocks on a full buffer.
private final class DrainedPipe: @unchecked Sendable {
    private let done = DispatchSemaphore(value: 0)
    private var data = Data()

    init(_ pipe: Pipe) {
        DispatchQueue.global().async { [self] in
            data = pipe.fileHandleForReading.readDataToEndOfFile()
            done.signal()
        }
    }

    /// Waits for the pipe to close, then returns everything it held.
    func finish() -> String {
        done.wait()
        return String(decoding: data, as: UTF8.self)
    }
}

/// Stops the process when the task is cancelled, even if that happens before it has started.
private final class Cancellation: @unchecked Sendable {
    private let lock = NSLock()
    private let process: Process
    private var isStarted = false
    private var isCancelled = false

    init(_ process: Process) {
        self.process = process
    }

    func started() {
        lock.withLock { isStarted = true }
        if lock.withLock({ isCancelled }) { process.terminate() }
    }

    func cancel() {
        let running = lock.withLock { () -> Bool in
            isCancelled = true
            return isStarted
        }
        if running { process.terminate() }
    }
}

/// The machine's agent command: `agentcmd opus` prints it as a JSON array.
public enum AgentCommand {
    public static let agentcmd = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: ".config/agents/bin/agentcmd")

    public static func resolve(model: String = "opus", agentcmd: URL = AgentCommand.agentcmd) throws -> [String] {
        let process = Process()
        process.executableURL = agentcmd
        process.arguments = [model]
        let stdout = Pipe()
        process.standardOutput = stdout
        do {
            try process.run()
        } catch {
            throw AnalysisError.agentFailed("couldn't run \(agentcmd.path): \(error.localizedDescription)")
        }
        let output = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
            let command = try? JSONDecoder().decode([String].self, from: output), !command.isEmpty
        else { throw AnalysisError.agentFailed("\(agentcmd.lastPathComponent) \(model) gave no command to run") }
        return command
    }
}

import Foundation

/// Runs an agent command to completion: the prompt goes in as the last argument, or on stdin
/// when the command is `claude` or `pi`. Cancelling the task stops the process.
///
/// The blocking reads, writes and waits here each get a thread of their own, never one from
/// Dispatch's shared pool: that pool stops at 64 threads, so with enough runs at once the reads
/// would fill it and the writes they wait on would never start.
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
        let sendsOnStdin = ["claude", "pi"].contains(URL(filePath: command.first ?? "").lastPathComponent)
        process.arguments = sendsOnStdin ? command : command + [prompt]
        process.environment = Self.environment()
        let stdin = Pipe(), stdout = Pipe(), stderr = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr

        let cancellation = Cancellation(process)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                Thread.detachNewThread {
                    do {
                        try process.run()
                    } catch {
                        continuation.resume(throwing: Failure(message: error.localizedDescription))
                        return
                    }
                    cancellation.started()
                    let errors = DrainedPipe(stderr)
                    if sendsOnStdin {
                        Thread.detachNewThread {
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

    private static func environment() -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = AgentCommand.searchDirectories.map(\.path).joined(separator: ":")
        return environment
    }
}

/// Reads a pipe on its own thread so a chatty process never blocks on a full buffer.
private final class DrainedPipe: @unchecked Sendable {
    private let done = DispatchSemaphore(value: 0)
    private var data = Data()

    init(_ pipe: Pipe) {
        Thread.detachNewThread { [self] in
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

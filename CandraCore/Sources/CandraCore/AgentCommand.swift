import Foundation

/// A custom AI command chosen in Settings, kept under `AgentCommand` in `UserDefaults`. Without one,
/// Candra detects an agent automatically.
public struct AgentCommandSetting: Sendable {
    public static let key = "AgentCommand"

    private let store: any SettingsStore

    public init(store: any SettingsStore = UserDefaults.standard) {
        self.store = store
    }

    /// The custom command, or nil while on automatic.
    public var custom: String? { nil }

    /// Sets the custom command. A blank one goes back to automatic.
    public func set(_ command: String) {}

    /// Forgets the custom command.
    public func useAutomatic() {}
}

/// The command that runs the AI: a custom one, else `agentcmd opus` (a JSON array), else the first of
/// `claude`, `opencode` and `pi` found.
public enum AgentCommand {
    public static let agentcmd = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: ".config/agents/bin/agentcmd")

    public static func resolve(
        custom: String? = nil, model: String = "opus", agentcmd: URL = AgentCommand.agentcmd,
        searchPath: [URL] = AgentCommand.searchDirectories
    ) throws -> [String] {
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

    /// Where agents are looked for and run from.
    public static var searchDirectories: [URL] { [] }
}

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
    public var custom: String? {
        store.string(forKey: Self.key).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Sets the custom command. A blank one goes back to automatic.
    public func set(_ command: String) {
        let command = command.trimmingCharacters(in: .whitespacesAndNewlines)
        if command.isEmpty {
            useAutomatic()
        } else {
            store.set(command, forKey: Self.key)
        }
    }

    /// Forgets the custom command.
    public func useAutomatic() {
        store.remove(forKey: Self.key)
    }
}

/// The command that runs the AI: a custom one, else `agentcmd opus` (a JSON array), else the first of
/// `claude`, `opencode` and `pi` found.
public enum AgentCommand {
    public static let agentcmd = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: ".config/agents/bin/agentcmd")

    /// The agents tried in automatic mode, in order, with the flags that run them.
    private static let detected: [[String]] = [["claude", "-p", "--model"], ["opencode", "run"], ["pi", "-p"]]

    /// A custom command wins; then `agentcmd` if it exists (its failure is reported, not skipped); then the
    /// first agent found in `searchPath`. A program found there is given by its full path.
    public static func resolve(
        custom: String? = nil, model: String = "opus", agentcmd: URL = AgentCommand.agentcmd,
        searchPath: [URL] = AgentCommand.searchDirectories
    ) throws -> [String] {
        if let words = custom.map({ words(in: $0).map { ($0 as NSString).expandingTildeInPath } }),
            let program = words.first
        {
            return [find(program, in: searchPath) ?? program] + words.dropFirst()
        }
        if FileManager.default.fileExists(atPath: agentcmd.path) {
            return try run(agentcmd, model: model)
        }
        for var command in detected {
            guard let path = find(command[0], in: searchPath) else { continue }
            command[0] = path
            if command.last == "--model" { command.append(model) }
            return command
        }
        throw AnalysisError.noAgentFound
    }

    private static func run(_ agentcmd: URL, model: String) throws -> [String] {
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

    /// The full path of the executable called `name` in the first folder that has one. A name with a
    /// slash is already a path.
    private static func find(_ name: String, in folders: [URL]) -> String? {
        guard !name.contains("/") else { return nil }
        return folders.map { $0.appending(path: name).path }
            .first {
                var isFolder: ObjCBool = false
                return FileManager.default.isExecutableFile(atPath: $0)
                    && FileManager.default.fileExists(atPath: $0, isDirectory: &isFolder) && !isFolder.boolValue
            }
    }

    /// Splits a typed command into words, keeping what is inside single or double quotes together.
    static func words(in command: String) -> [String] {
        var words: [String] = []
        var current = ""
        var started = false
        var quote: Character?
        for character in command {
            if let open = quote {
                if character == open { quote = nil } else { current.append(character) }
            } else if character == "\"" || character == "'" {
                quote = character
                started = true
            } else if character.isWhitespace {
                if started { words.append(current) }
                current = ""
                started = false
            } else {
                current.append(character)
                started = true
            }
        }
        if started { words.append(current) }
        return words
    }

    /// Where agents are looked for and run from: the `PATH`, plus where agent tools usually live. A
    /// Dock-launched app has a short `PATH`, so this includes the mise shims, where `pi` lives when installed
    /// with `mise`.
    public static var searchDirectories: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let path = (ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin").split(separator: ":").map(String.init)
        let extra = [
            "\(home)/.local/bin", "\(home)/.opencode/bin", "\(home)/.local/share/mise/shims", "/opt/homebrew/bin",
            "/usr/local/bin",
        ]
        return (path + extra).map { URL(filePath: $0, directoryHint: .isDirectory) }
    }
}

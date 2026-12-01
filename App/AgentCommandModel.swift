import CandraCore
import Foundation
import Observation

/// The AI command row in Settings: the custom command as typed, and the command Candra will run.
@MainActor
@Observable
final class AgentCommandModel {
    /// The custom command as typed; empty while on automatic. Setting it overrides automatic straight away.
    var custom: String {
        didSet {
            setting.set(custom)
            update()
        }
    }
    private(set) var usingAutomatic: Bool
    /// Plain words saying what Candra will run, or why it can't; nil until worked out.
    private(set) var caption: String?

    @ObservationIgnored private let setting: AgentCommandSetting
    /// What automatic detection found when Settings was last opened, so typing doesn't rerun `agentcmd`.
    @ObservationIgnored private var automatic: String?
    @ObservationIgnored private var detecting: Task<Void, Never>?

    init(setting: AgentCommandSetting = AgentCommandSetting()) {
        self.setting = setting
        custom = setting.custom ?? ""
        usingAutomatic = setting.custom == nil
    }

    func useAutomatic() {
        custom = ""
    }

    /// Detects the automatic command afresh (it may have been installed since), off the main thread: it may
    /// run `agentcmd`. Called when Settings opens.
    func refresh() {
        automatic = nil
        guard detecting == nil else { return }
        detecting = Task {
            let found = await Task.detached { Self.automaticCaption() }.value
            automatic = found
            detecting = nil
            update()
        }
        update()
    }

    private func update() {
        let custom = setting.custom
        usingAutomatic = custom == nil
        caption = custom.map(Self.customCaption) ?? automatic
    }

    private nonisolated static func automaticCaption() -> String {
        do {
            return "Automatic: " + shown(try AgentCommand.resolve())
        } catch AnalysisError.noAgentFound {
            return "No AI agent found. Install claude, opencode or pi, or enter a command."
        } catch AnalysisError.agentFailed(let message) {
            return "Automatic detection failed: \(message)"
        } catch {
            return error.localizedDescription
        }
    }

    /// A custom command is only looked up, never run, so this is quick enough for every keystroke.
    private static func customCaption(_ custom: String) -> String {
        guard let command = try? AgentCommand.resolve(custom: custom), let program = command.first,
            !program.isEmpty
        else { return "Enter the command that runs your AI." }
        var isFolder: ObjCBool = false
        guard program.contains("/"), FileManager.default.isExecutableFile(atPath: program),
            FileManager.default.fileExists(atPath: program, isDirectory: &isFolder), !isFolder.boolValue
        else {
            return "Can't find \(program): Candra won't be able to run it."
        }
        return "Candra will run: " + shown(command)
    }

    private nonisolated static func shown(_ command: [String]) -> String {
        ([(command[0] as NSString).abbreviatingWithTildeInPath] + command.dropFirst()).joined(separator: " ")
    }
}

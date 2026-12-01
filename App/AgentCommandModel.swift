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
            refresh()
        }
    }
    private(set) var usingAutomatic: Bool
    /// Plain words saying what Candra will run, or why it can't; nil until worked out.
    private(set) var caption: String?

    @ObservationIgnored private let setting: AgentCommandSetting
    @ObservationIgnored private var resolving: Task<Void, Never>?

    init(setting: AgentCommandSetting = AgentCommandSetting()) {
        self.setting = setting
        custom = setting.custom ?? ""
        usingAutomatic = setting.custom == nil
    }

    func useAutomatic() {
        custom = ""
    }

    /// Works out the command off the main thread: in automatic mode it may run `agentcmd`.
    func refresh() {
        usingAutomatic = setting.custom == nil
        let custom = setting.custom
        resolving?.cancel()
        resolving = Task {
            let caption = await Task.detached { Self.caption(custom: custom) }.value
            guard !Task.isCancelled else { return }
            self.caption = caption
        }
    }

    private nonisolated static func caption(custom: String?) -> String {
        do {
            let command = try AgentCommand.resolve(custom: custom)
            let words = [(command[0] as NSString).abbreviatingWithTildeInPath] + command.dropFirst()
            return (custom == nil ? "Automatic: " : "Candra will run: ") + words.joined(separator: " ")
        } catch AnalysisError.noAgentFound {
            return "No AI agent found. Install claude, opencode or pi, or enter a command."
        } catch AnalysisError.agentFailed(let message) {
            return "Automatic detection failed: \(message)"
        } catch {
            return error.localizedDescription
        }
    }
}

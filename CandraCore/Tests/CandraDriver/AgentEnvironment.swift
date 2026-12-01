import Foundation

/// A temporary stand-in for the machine's agents: a `bin` folder and a mise `shims` folder (both searched for
/// agents), and a path for `agentcmd`. Every agent it installs is the one fake, so specs never call a real model.
/// It deletes only the folder it created.
public final class AgentEnvironment: @unchecked Sendable {
    private let root: URL
    private let fake: FakeAgentCommand
    private let bin: URL
    private let shims: URL
    public let agentcmd: URL

    public init(running fake: FakeAgentCommand) throws {
        self.fake = fake
        root = FileManager.default.temporaryDirectory
            .appending(path: "CandraMachine-\(UUID().uuidString)", directoryHint: .isDirectory)
        bin = root.appending(path: "bin", directoryHint: .isDirectory)
        shims = root.appending(path: "shims", directoryHint: .isDirectory)
        agentcmd = root.appending(path: "dotfiles/agentcmd")
        for folder in [bin, shims, agentcmd.deletingLastPathComponent()] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    /// Where Candra looks for agents.
    public var searchPath: [URL] { [bin, shims] }

    /// Whether this program is one of the fakes installed here, rather than something on the real machine.
    public func owns(_ program: String) -> Bool {
        program.hasPrefix(root.path + "/")
    }

    /// Installs an agent called `name` on the `PATH`, or in the mise shims.
    public func install(_ name: String, inMiseShims: Bool = false) throws {
        try write(
            "#!/bin/sh\nCANDRA_FAKE_NAME=\(name) exec '\(fake.url.path)' \"$@\"\n",
            to: (inMiseShims ? shims : bin).appending(path: name))
    }

    /// Installs `agentcmd`, which prints a command that runs an agent called `name`.
    public func installAgentcmd(running name: String) throws {
        let agent = root.appending(path: "dotfiles/\(name)")
        try write("#!/bin/sh\nCANDRA_FAKE_NAME=\(name) exec '\(fake.url.path)' \"$@\"\n", to: agent)
        try write("#!/bin/sh\necho '[\"\(agent.path)\"]'\n", to: agentcmd)
    }

    private func write(_ script: String, to url: URL) throws {
        try script.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }
}

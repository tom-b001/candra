import Foundation

/// Where the setting is kept: `UserDefaults` in the app, memory in tests.
public protocol SettingsStore: Sendable {
    func string(forKey key: String) -> String?
    func set(_ value: String, forKey key: String)
    func remove(forKey key: String)
}

extension UserDefaults: @retroactive @unchecked Sendable, SettingsStore {
    public func set(_ value: String, forKey key: String) { set(value as Any, forKey: key) }
    public func remove(forKey key: String) { removeObject(forKey: key) }
}

/// A store that lives only as long as it does.
public final class InMemorySettings: SettingsStore, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: String] = [:]

    public init() {}

    public func string(forKey key: String) -> String? { lock.withLock { values[key] } }
    public func set(_ value: String, forKey key: String) { lock.withLock { values[key] = value } }
    public func remove(forKey key: String) { lock.withLock { values[key] = nil } }
}

/// Which Hex folder Candra reads: the one chosen in Settings, else the default. The choice is kept under
/// `HexFolder` in `UserDefaults`, so launching with `-HexFolder <path>` overrides it.
public struct HexFolderSetting: Sendable {
    public static let key = "HexFolder"

    private let store: any SettingsStore
    public let defaultFolder: URL

    public init(store: any SettingsStore = UserDefaults.standard, defaultFolder: URL = MeetingLibrary.hexFolder) {
        self.store = store
        self.defaultFolder = defaultFolder
    }

    /// The folder chosen, or nil while on the default.
    public var chosen: URL? {
        store.string(forKey: Self.key).map { URL(filePath: $0, directoryHint: .isDirectory) }
    }

    /// The folder to read.
    public var folder: URL { chosen ?? defaultFolder }

    public func choose(_ folder: URL) {
        store.set(folder.path, forKey: Self.key)
    }

    /// Forgets the choice.
    public func useDefault() {
        store.remove(forKey: Self.key)
    }
}

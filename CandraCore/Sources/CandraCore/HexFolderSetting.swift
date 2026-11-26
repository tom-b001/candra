import Foundation

/// Which Hex folder Candra reads: the one chosen in Settings, else the default. The choice is kept in
/// `UserDefaults` under `HexFolder`, so launching with `-HexFolder <path>` overrides it.
public struct HexFolderSetting: @unchecked Sendable {
    public static let key = "HexFolder"

    private let defaults: UserDefaults
    public let defaultFolder: URL

    public init(defaults: UserDefaults = .standard, defaultFolder: URL = MeetingLibrary.hexFolder) {
        self.defaults = defaults
        self.defaultFolder = defaultFolder
    }

    /// The folder chosen, or nil while on the default.
    public var chosen: URL? {
        defaults.string(forKey: Self.key).map { URL(filePath: $0, directoryHint: .isDirectory) }
    }

    /// The folder to read.
    public var folder: URL { chosen ?? defaultFolder }

    public func choose(_ folder: URL) {
        defaults.set(folder.path, forKey: Self.key)
    }

    /// Forgets the choice.
    public func useDefault() {
        defaults.removeObject(forKey: Self.key)
    }
}

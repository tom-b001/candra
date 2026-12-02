import Foundation

/// The meetings of the chosen Hex folder, kept up to date, and the open meeting. Choosing another folder (or the
/// default) switches at once: the list is the new folder's, the watcher moves to it and the open meeting closes.
public final class MeetingShelf: @unchecked Sendable {
    public let setting: HexFolderSetting
    private let titles: TitleStore?
    private let onChange: @Sendable () -> Void
    private let lock = NSLock()
    private var currentLibrary: MeetingLibrary
    private var currentMeetings: [Meeting] = []
    private var currentProblem: String?
    private var currentOpen: Meeting?
    private var watcher: MeetingWatcher?
    private var appearanceWatcher: FolderAppearanceWatcher?
    private var generation = 0

    /// `onChange` is called, from any thread, whenever the list, the problem or the open meeting changes.
    /// `titles` holds the names you gave meetings; without it meetings keep their Hex titles.
    public init(
        setting: HexFolderSetting = HexFolderSetting(), titles: TitleStore? = nil,
        onChange: @escaping @Sendable () -> Void = {}
    ) {
        self.setting = setting
        self.titles = titles
        self.onChange = onChange
        currentLibrary = MeetingLibrary(folder: setting.folder, titles: titles)
    }

    public var library: MeetingLibrary { lock.withLock { currentLibrary } }
    public var meetings: [Meeting] { lock.withLock { currentMeetings } }
    /// Why there is no list (the Hex folder is missing), or nil.
    public var problem: String? { lock.withLock { currentProblem } }
    public var opened: Meeting? { lock.withLock { currentOpen } }

    /// Reads the setting's folder and starts watching it.
    public func start() {
        let library = MeetingLibrary(folder: setting.folder, titles: titles)
        let (generation, old, oldAppearance) = lock.withLock { () -> (Int, MeetingWatcher?, FolderAppearanceWatcher?) in
            self.generation += 1
            defer {
                watcher = nil; appearanceWatcher = nil
                currentLibrary = library; currentMeetings = []; currentProblem = nil; currentOpen = nil
            }
            return (self.generation, watcher, appearanceWatcher)
        }
        old?.stop()
        oldAppearance?.stop()
        begin(library, generation: generation)
        onChange()
    }

    private func begin(_ library: MeetingLibrary, generation: Int) {
        do {
            let watching = try library.watch { [weak self] meetings in
                guard let self else { return }
                let current = self.lock.withLock { () -> Bool in
                    guard self.generation == generation else { return false }
                    self.currentMeetings = meetings
                    self.currentProblem = nil
                    return true
                }
                if current { self.onChange() }
            } onFailure: { [weak self] error in
                guard let self else { return }
                let current = self.lock.withLock { () -> Bool in
                    guard self.generation == generation else { return false }
                    self.currentMeetings = []
                    self.currentProblem = error.localizedDescription
                    return true
                }
                if current { self.onChange() }
            }
            let meetings = try library.meetings()
            let kept = lock.withLock { () -> Bool in
                guard self.generation == generation else { return false }
                watcher = watching
                if currentProblem == nil { currentMeetings = meetings }
                return true
            }
            if !kept { watching.stop() }
        } catch {
            let waiting = FolderAppearanceWatcher(folder: library.folder) { [weak self] in
                self?.folderAppeared(generation: generation)
            }
            let kept = lock.withLock { () -> Bool in
                guard self.generation == generation else { return false }
                currentProblem = error.localizedDescription
                appearanceWatcher = waiting
                return true
            }
            if !kept {
                waiting.stop()
            } else if FileManager.default.fileExists(atPath: library.folder.path) {
                folderAppeared(generation: generation)
            }
        }
    }

    private func folderAppeared(generation: Int) {
        let (library, old) = lock.withLock { () -> (MeetingLibrary?, FolderAppearanceWatcher?) in
            guard self.generation == generation, appearanceWatcher != nil else { return (nil, nil) }
            defer { appearanceWatcher = nil }
            return (currentLibrary, appearanceWatcher)
        }
        guard let library else { return }
        old?.stop()
        lock.withLock { if self.generation == generation { currentProblem = nil } }
        begin(library, generation: generation)
        onChange()
    }

    public func choose(_ folder: URL) {
        setting.choose(folder)
        start()
    }

    public func useDefault() {
        setting.useDefault()
        start()
    }

    /// Opens a meeting, with its turns, by its file name.
    public func open(fileName: String) throws {
        let meeting = try library.meeting(fileName: fileName)
        lock.withLock { currentOpen = meeting }
        onChange()
    }
}

extension MeetingShelf {
    /// Names a meeting in Candra only, by its file name; a blank name brings back its Hex title. The list and the open
    /// meeting show it at once. Throws, changing nothing, if the name can't be saved.
    public func rename(fileName: String, to title: String) throws {
        try titles?.set(title, for: fileName)
        let library = self.library
        let meetings = try? library.meetings()
        let reopened = opened.flatMap { $0.fileName == fileName ? try? library.meeting(fileName: fileName) : nil }
        lock.withLock {
            if let meetings, currentProblem == nil { currentMeetings = meetings }
            if let reopened { currentOpen = reopened }
        }
        onChange()
    }

    /// Brings back a meeting's Hex title.
    public func resetTitle(fileName: String) throws {
        try rename(fileName: fileName, to: "")
    }
}

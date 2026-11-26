import Foundation

/// The meetings of the chosen Hex folder, kept up to date, and the open meeting. Choosing another folder (or the
/// default) switches at once: the list is the new folder's, the watcher moves to it and the open meeting closes.
public final class MeetingShelf: @unchecked Sendable {
    public let setting: HexFolderSetting
    private let onChange: @Sendable () -> Void
    private let lock = NSLock()
    private var currentLibrary: MeetingLibrary
    private var currentMeetings: [Meeting] = []
    private var currentProblem: String?
    private var currentOpen: Meeting?
    private var watcher: MeetingWatcher?

    /// `onChange` is called, from any thread, whenever the list, the problem or the open meeting changes.
    public init(setting: HexFolderSetting = HexFolderSetting(), onChange: @escaping @Sendable () -> Void = {}) {
        self.setting = setting
        self.onChange = onChange
        currentLibrary = MeetingLibrary(folder: setting.folder)
    }

    public var library: MeetingLibrary { lock.withLock { currentLibrary } }
    public var meetings: [Meeting] { lock.withLock { currentMeetings } }
    /// Why there is no list (the Hex folder is missing), or nil.
    public var problem: String? { lock.withLock { currentProblem } }
    public var opened: Meeting? { lock.withLock { currentOpen } }

    /// Reads the setting's folder and starts watching it.
    public func start() {
        let library = MeetingLibrary(folder: setting.folder)
        let old = lock.withLock { () -> MeetingWatcher? in
            defer { watcher = nil; currentLibrary = library; currentMeetings = []; currentProblem = nil; currentOpen = nil }
            return watcher
        }
        old?.stop()
        do {
            let watching = try library.watch { [weak self] meetings in
                guard let self, self.library.folder == library.folder else { return }
                self.lock.withLock { self.currentMeetings = meetings }
                self.onChange()
            }
            let meetings = try library.meetings()
            lock.withLock { watcher = watching; currentMeetings = meetings }
        } catch {
            lock.withLock { currentProblem = error.localizedDescription }
        }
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

    public func closeMeeting() {
        lock.withLock { currentOpen = nil }
        onChange()
    }
}

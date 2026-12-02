import CoreServices
import Foundation

public enum MeetingLibraryError: Error, Equatable, LocalizedError {
    case hexFolderMissing(URL)
    case meetingNotFound(String)

    public var errorDescription: String? {
        switch self {
        case .hexFolderMissing(let url): "The Hex folder is missing. Candra looked in \(url.path)."
        case .meetingNotFound(let name): "There's no meeting in the Hex folder called \(name)."
        }
    }
}

/// The meetings in a Hex folder, under the names you gave them (if it has a `TitleStore`). Read-only: it never writes
/// to the folder.
public struct MeetingLibrary: Sendable {
    public static let hexFolder = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Documents/Hex Meetings", directoryHint: .isDirectory)

    public let folder: URL
    public let titles: TitleStore?

    public init(folder: URL = MeetingLibrary.hexFolder, titles: TitleStore? = nil) {
        self.folder = folder
        self.titles = titles
    }

    /// The Hex transcripts in the folder (headers only, no turns), newest first by the date in their header. Other files
    /// are skipped.
    public func meetings() throws -> [Meeting] {
        try requireFolder()
        let names = titles?.titles() ?? [:]
        return try FileManager.default
            .contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "md" }
            .compactMap { file in
                (try? String(contentsOf: file, encoding: .utf8))
                    .flatMap { Meeting(fileName: file.lastPathComponent, transcript: $0, parsingTurns: false) }
                    .map { names[$0.fileName].map($0.titled) ?? $0 }
            }
            .sorted { $0.date > $1.date }
    }

    /// Opens one meeting, with its turns, by its file name in the Hex folder.
    public func meeting(fileName: String) throws -> Meeting {
        try requireFolder()
        let file = folder.appending(path: fileName)
        guard !fileName.isEmpty, !fileName.contains("/"), !fileName.hasPrefix("."),
            let text = try? String(contentsOf: file, encoding: .utf8),
            let meeting = Meeting(fileName: fileName, transcript: text)
        else { throw MeetingLibraryError.meetingNotFound(fileName) }
        return titles?.titles()[fileName].map(meeting.titled) ?? meeting
    }

    private func requireFolder() throws {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder), isFolder.boolValue
        else { throw MeetingLibraryError.hexFolderMissing(folder) }
    }

    /// Calls `onChange` with the new list whenever the folder changes, until the returned
    /// watcher is stopped or released.
    /// `onFailure` is called instead when the folder can no longer be listed (say, it was deleted).
    public func watch(
        onChange: @escaping @Sendable ([Meeting]) -> Void,
        onFailure: @escaping @Sendable (Error) -> Void = { _ in }
    ) throws -> MeetingWatcher {
        try requireFolder()
        return MeetingWatcher(library: self, onChange: onChange, onFailure: onFailure)
    }
}

/// Waits for a missing folder to appear by watching its nearest existing ancestor with FSEvents.
public final class FolderAppearanceWatcher: @unchecked Sendable {
    private let folder: URL
    private let onAppear: @Sendable () -> Void
    private let queue = DispatchQueue(label: "candra.folder-appearance-watcher")
    private let onQueue = DispatchSpecificKey<Void>()
    private let lock = NSLock()
    private var stream: FSEventStreamRef?

    public init(folder: URL, onAppear: @escaping @Sendable () -> Void) {
        self.folder = folder
        self.onAppear = onAppear
        var ancestor = folder.deletingLastPathComponent()
        while !FileManager.default.fileExists(atPath: ancestor.path), ancestor.path != "/" {
            ancestor = ancestor.deletingLastPathComponent()
        }
        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
            Unmanaged<FolderAppearanceWatcher>.fromOpaque(info!).takeUnretainedValue().changed()
        }
        let stream = FSEventStreamCreate(
            nil, callback, &context, [ancestor.path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.1,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents))!
        queue.setSpecific(key: onQueue, value: ())
        FSEventStreamSetDispatchQueue(stream, queue)
        FSEventStreamStart(stream)
        self.stream = stream
    }

    deinit { stop() }

    /// Stops watching. Once it returns, `onAppear` is not called again (unless called from `onAppear` itself).
    public func stop() {
        let stopping = lock.withLock { () -> FSEventStreamRef? in
            defer { stream = nil }
            return stream
        }
        guard let stopping else { return }
        FSEventStreamStop(stopping)
        FSEventStreamInvalidate(stopping)
        FSEventStreamRelease(stopping)
        if DispatchQueue.getSpecific(key: onQueue) == nil { queue.sync {} }
    }

    private func changed() {
        guard lock.withLock({ stream != nil }) else { return }
        var isFolder: ObjCBool = false
        if FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder), isFolder.boolValue {
            onAppear()
        }
    }
}

/// Watches a Hex folder with FSEvents.
public final class MeetingWatcher: @unchecked Sendable {
    private let library: MeetingLibrary
    private let onChange: @Sendable ([Meeting]) -> Void
    private let onFailure: @Sendable (Error) -> Void
    private let queue = DispatchQueue(label: "candra.meeting-watcher")
    private let onQueue = DispatchSpecificKey<Void>()
    private let lock = NSLock()
    private var stream: FSEventStreamRef?

    fileprivate init(
        library: MeetingLibrary, onChange: @escaping @Sendable ([Meeting]) -> Void,
        onFailure: @escaping @Sendable (Error) -> Void
    ) {
        self.library = library
        self.onChange = onChange
        self.onFailure = onFailure

        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
            Unmanaged<MeetingWatcher>.fromOpaque(info!).takeUnretainedValue().folderChanged()
        }
        let stream = FSEventStreamCreate(
            nil, callback, &context, [library.folder.path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.1,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagWatchRoot))!
        queue.setSpecific(key: onQueue, value: ())
        FSEventStreamSetDispatchQueue(stream, queue)
        FSEventStreamStart(stream)
        self.stream = stream
    }

    deinit { stop() }

    /// Stops watching. Once it returns, `onChange` is not called again (when called from
    /// `onChange` itself, it returns without waiting for that call to finish).
    public func stop() {
        let stopping = lock.withLock { () -> FSEventStreamRef? in
            defer { stream = nil }
            return stream
        }
        guard let stopping else { return }
        FSEventStreamStop(stopping)
        FSEventStreamInvalidate(stopping)
        FSEventStreamRelease(stopping)
        // A callback already running on the queue finishes before this returns.
        if DispatchQueue.getSpecific(key: onQueue) == nil { queue.sync {} }
    }

    private func folderChanged() {
        guard lock.withLock({ stream != nil }) else { return }
        do {
            onChange(try library.meetings())
        } catch {
            onFailure(error)
        }
    }
}

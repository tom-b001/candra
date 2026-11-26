import CandraCore
import Foundation
import Observation

@MainActor
@Observable
final class MeetingListModel {
    private(set) var meetings: [Meeting] = []
    private(set) var problem: String?
    let library: MeetingLibrary
    private var watcher: MeetingWatcher?

    /// `-HexFolder <path>` at launch reads another folder instead of the Hex folder (for trying
    /// synthetic transcripts).
    init(library: MeetingLibrary = MeetingListModel.launchLibrary()) {
        self.library = library
    }

    func start() {
        do {
            watcher = try library.watch { meetings in
                Task { @MainActor [weak self] in self?.meetings = meetings }
            }
            meetings = try library.meetings()
        } catch {
            problem = error.localizedDescription
        }
    }

    private nonisolated static func launchLibrary() -> MeetingLibrary {
        guard let path = UserDefaults.standard.string(forKey: "HexFolder") else { return MeetingLibrary() }
        return MeetingLibrary(folder: URL(filePath: path, directoryHint: .isDirectory))
    }
}

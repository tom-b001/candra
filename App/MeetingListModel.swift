import CandraCore
import Observation

@MainActor
@Observable
final class MeetingListModel {
    private(set) var meetings: [Meeting] = []
    private(set) var problem: String?
    private var watcher: MeetingWatcher?

    func start(library: MeetingLibrary = MeetingLibrary()) {
        do {
            watcher = try library.watch { meetings in
                Task { @MainActor [weak self] in self?.meetings = meetings }
            }
            meetings = try library.meetings()
        } catch {
            problem = error.localizedDescription
        }
    }
}

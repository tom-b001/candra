import CandraCore
import Foundation
import Observation

@MainActor
@Observable
final class MeetingListModel {
    private(set) var meetings: [Meeting] = []
    private(set) var problem: String?
    private(set) var library: MeetingLibrary
    private(set) var usingDefault: Bool
    @ObservationIgnored private var shelf: MeetingShelf!

    /// The chosen Hex folder is kept under `HexFolder`, so launching with `-HexFolder <path>` overrides it (for
    /// trying synthetic transcripts).
    init(setting: HexFolderSetting = HexFolderSetting()) {
        library = MeetingLibrary(folder: setting.folder)
        usingDefault = setting.chosen == nil
        shelf = MeetingShelf(setting: setting) { [weak self] in
            Task { @MainActor in self?.refresh() }
        }
    }

    @ObservationIgnored private var started = false

    func start() {
        guard !started else { return }
        started = true
        shelf.start()
        refresh()
    }

    func choose(_ folder: URL) { shelf.choose(folder) }

    func useDefault() { shelf.useDefault() }

    private func refresh() {
        library = shelf.library
        meetings = shelf.meetings
        problem = shelf.problem
        usingDefault = shelf.setting.chosen == nil
    }
}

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
    /// File names of the meetings you gave a name of your own.
    private(set) var renamed: Set<String> = []
    var renameProblem: String?
    @ObservationIgnored private var shelf: MeetingShelf!

    /// The chosen Hex folder is kept under `HexFolder`, so launching with `-HexFolder <path>` overrides it (for
    /// trying synthetic transcripts).
    init(setting: HexFolderSetting = HexFolderSetting()) {
        library = MeetingLibrary(folder: setting.folder, titles: .standard)
        usingDefault = setting.chosen == nil
        shelf = MeetingShelf(setting: setting, titles: .standard) { [weak self] in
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

    /// Names a meeting in Candra only; a blank name brings back its Hex title.
    func rename(_ meeting: Meeting, to title: String) {
        do {
            try shelf.rename(fileName: meeting.fileName, to: title)
        } catch {
            renameProblem = "The new name couldn't be saved: \(error.localizedDescription)"
        }
    }

    /// Brings back a meeting's Hex title.
    func resetName(of meeting: Meeting) {
        do {
            try shelf.resetTitle(fileName: meeting.fileName)
        } catch {
            renameProblem = "The name couldn't be reset: \(error.localizedDescription)"
        }
    }

    private func refresh() {
        library = shelf.library
        renamed = Set(shelf.library.titles?.titles().keys.map { $0 } ?? [])
        meetings = shelf.meetings
        problem = shelf.problem
        usingDefault = shelf.setting.chosen == nil
    }
}

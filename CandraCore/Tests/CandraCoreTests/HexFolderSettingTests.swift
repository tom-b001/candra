import CandraCore
import Foundation
import Testing

struct HexFolderSettingTests {
    let name = "CandraTests-\(UUID().uuidString)"
    let usual = URL(filePath: "/tmp/usual", directoryHint: .isDirectory)

    func setting() -> HexFolderSetting {
        HexFolderSetting(defaults: UserDefaults(suiteName: name)!, defaultFolder: usual)
    }

    @Test func readsTheDefaultUntilAFolderIsChosen() {
        #expect(setting().chosen == nil)
        #expect(setting().folder == usual)
    }

    @Test func remembersTheChoiceInANewSetting() {
        let other = URL(filePath: "/tmp/other", directoryHint: .isDirectory)
        setting().choose(other)
        #expect(setting().folder.path == other.path)
        #expect(setting().chosen?.path == other.path)
        UserDefaults(suiteName: name)!.removePersistentDomain(forName: name)
    }

    @Test func useDefaultForgetsTheChoice() {
        let value = setting()
        value.choose(URL(filePath: "/tmp/other", directoryHint: .isDirectory))
        value.useDefault()
        #expect(setting().chosen == nil)
        #expect(setting().folder == usual)
    }
}

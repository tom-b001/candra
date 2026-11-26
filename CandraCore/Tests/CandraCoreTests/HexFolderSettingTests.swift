import CandraCore
import Foundation
import Testing

struct HexFolderSettingTests {
    let store = InMemorySettings()
    let usual = URL(filePath: "/tmp/usual", directoryHint: .isDirectory)
    let other = URL(filePath: "/tmp/other", directoryHint: .isDirectory)

    func setting() -> HexFolderSetting {
        HexFolderSetting(store: store, defaultFolder: usual)
    }

    @Test func readsTheDefaultUntilAFolderIsChosen() {
        #expect(setting().chosen == nil)
        #expect(setting().folder == usual)
    }

    @Test func remembersTheChoiceInANewSetting() {
        setting().choose(other)
        #expect(setting().folder.path == other.path)
        #expect(setting().chosen?.path == other.path)
    }

    @Test func useDefaultForgetsTheChoice() {
        setting().choose(other)
        setting().useDefault()
        #expect(setting().chosen == nil)
        #expect(setting().folder == usual)
    }

    @Test func theChoiceIsKeptUnderTheKeyTheLaunchArgumentOverrides() {
        setting().choose(other)
        #expect(store.string(forKey: "HexFolder") == other.path)
    }
}

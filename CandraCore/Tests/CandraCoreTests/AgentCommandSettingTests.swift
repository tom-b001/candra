import CandraCore
import Testing

struct AgentCommandSettingTests {
    let store = InMemorySettings()

    @Test func isAutomaticUntilACommandIsSet() {
        #expect(AgentCommandSetting(store: store).custom == nil)
    }

    @Test func remembersTheCommandInANewSetting() {
        AgentCommandSetting(store: store).set("pi -p --model fast")
        #expect(AgentCommandSetting(store: store).custom == "pi -p --model fast")
        #expect(store.string(forKey: "AgentCommand") == "pi -p --model fast")
    }

    @Test func useAutomaticForgetsTheCommand() {
        let setting = AgentCommandSetting(store: store)
        setting.set("pi -p")
        setting.useAutomatic()
        #expect(setting.custom == nil)
    }

    @Test func aBlankCommandGoesBackToAutomatic() {
        let setting = AgentCommandSetting(store: store)
        setting.set("pi -p")
        setting.set("   ")
        #expect(setting.custom == nil)
    }
}

import CandraCore
import SwiftUI

@main
struct CandraApp: App {
    @State private var model = MeetingListModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
        .commands { AboutCommands() }
        Window("About Candra", id: "about") {
            AboutView()
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .defaultPosition(.center)
        .commandsRemoved()
        Settings {
            SettingsView(model: model)
        }
    }
}

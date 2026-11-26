import CandraCore
import SwiftUI

@main
struct CandraApp: App {
    @State private var model = MeetingListModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
        Settings {
            SettingsView(model: model)
        }
    }
}

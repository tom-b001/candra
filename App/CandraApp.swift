import CandraCore
import SwiftUI

@main
struct CandraApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    var body: some View {
        Color.clear
            .frame(minWidth: 480, minHeight: 320)
    }
}

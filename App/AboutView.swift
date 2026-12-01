import AppKit
import SwiftUI

struct AboutView: View {
    private static let repository = URL(string: "https://github.com/tom-b001/candra")!

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
                .padding(.bottom, 10)
            Text("Candra")
                .font(.title2.bold())
            Text("Version \(version)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .textSelection(.enabled)
                .padding(.top, 4)
                .padding(.bottom, 12)
            Text("Turns Hex meeting transcripts into Radical Candor coaching.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 14)
            Link("github.com/tom-b001/candra", destination: Self.repository)
                .font(.callout)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 22)
        .frame(width: 320)
    }
}

struct AboutCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Candra") { openWindow(id: "about") }
        }
    }
}

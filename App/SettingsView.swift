import AppKit
import SwiftUI

struct SettingsView: View {
    let model: MeetingListModel
    @State private var agent = AgentCommandModel()

    var body: some View {
        Form {
            LabeledContent("Hex folder") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text((model.library.folder.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.background, in: RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary))
                        Button("Choose…", action: choose)
                        Button("Use default") { model.useDefault() }
                            .disabled(model.usingDefault)
                    }
                    Text("Candra reads meetings from here and never writes to it. Default: ~/Documents/Hex Meetings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            LabeledContent("AI command") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        TextField("AI command", text: $agent.custom, prompt: Text("Automatic"))
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled()
                        Button("Use automatic") { agent.useAutomatic() }
                            .disabled(agent.usingAutomatic)
                    }
                    Text(agent.caption ?? " ")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(24)
        .frame(width: 560)
        .onAppear { agent.refresh() }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = model.library.folder
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let url = panel.url { model.choose(url) }
    }
}

import CandraCore
import SwiftUI

struct ContentView: View {
    let model: MeetingListModel
    @State private var selection: String?
    @State private var feedback = FeedbackModel()
    /// The meeting being renamed in its row, and the name typed so far.
    @State private var renaming: String?
    @State private var draft = ""

    var body: some View {
        NavigationSplitView {
            Group {
                if let problem = model.problem {
                    ContentUnavailableView("Can't list meetings", systemImage: "folder.badge.questionmark", description: Text(problem))
                } else if model.meetings.isEmpty {
                    ContentUnavailableView("No meetings yet", systemImage: "waveform")
                } else {
                    List(model.meetings, id: \.fileName, selection: $selection) { meeting in
                        MeetingRow(
                            meeting: meeting, overall: feedback.overall(of: meeting), isRenaming: renaming == meeting.fileName,
                            draft: $draft,
                            commit: {
                                renaming = nil
                                if draft.trimmingCharacters(in: .whitespacesAndNewlines) != meeting.title {
                                    model.rename(meeting, to: draft)
                                }
                            },
                            cancel: { renaming = nil }
                        )
                        .contextMenu {
                            Button("Rename…") {
                                draft = meeting.title
                                renaming = meeting.fileName
                            }
                            Button("Reset to Hex name") { model.resetName(of: meeting) }
                                .disabled(!model.renamed.contains(meeting.fileName))
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 280)
        } detail: {
            if let listed = model.meetings.first(where: { $0.fileName == selection }) {
                MeetingDetailView(library: model.library, feedback: feedback, listed: listed)
            } else if model.problem == nil, !model.meetings.isEmpty {
                ContentUnavailableView("Pick a meeting", systemImage: "text.bubble")
            }
        }
        .frame(minWidth: 1100, minHeight: 480)
        .task { model.start() }
        .onChange(of: model.library.folder) {
            selection = nil
            renaming = nil
        }
        .alert(
            "Can't rename", isPresented: Binding(get: { model.renameProblem != nil }, set: { if !$0 { model.renameProblem = nil } })
        ) {
        } message: {
            Text(model.renameProblem ?? "")
        }
    }
}

struct MeetingRow: View {
    let meeting: Meeting
    let overall: Quadrant?
    var isRenaming = false
    @Binding var draft: String
    var commit: () -> Void = {}
    var cancel: () -> Void = {}
    @FocusState private var focused: Bool
    @State private var hadFocus = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                if isRenaming {
                    TextField("Name", text: $draft)
                        .font(.headline)
                        .focused($focused)
                        .onSubmit {
                            hadFocus = false
                            commit()
                        }
                        .onExitCommand {
                            hadFocus = false
                            cancel()
                        }
                        .task { focused = true }
                        .onChange(of: focused) {
                            if focused {
                                hadFocus = true
                            } else if hadFocus {
                                hadFocus = false
                                commit()
                            }
                        }
                } else {
                    Text(meeting.title).font(.headline)
                }
                Text("\(meeting.date.formatted(date: .complete, time: .shortened)) · \(meeting.durationText)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            if let overall {
                Spacer()
                Circle()
                    .fill(overall.color)
                    .frame(width: 10, height: 10)
                    .help(overall.title)
                    .accessibilityLabel("Analysed: \(overall.title)")
            }
        }
        .padding(.vertical, 2)
    }
}

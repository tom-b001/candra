import CandraCore
import SwiftUI

struct ContentView: View {
    @State private var model = MeetingListModel()
    @State private var selection: String?
    @State private var feedback = FeedbackModel()

    var body: some View {
        NavigationSplitView {
            Group {
                if let problem = model.problem {
                    ContentUnavailableView("Can't list meetings", systemImage: "folder.badge.questionmark", description: Text(problem))
                } else if model.meetings.isEmpty {
                    ContentUnavailableView("No meetings yet", systemImage: "waveform")
                } else {
                    List(model.meetings, id: \.fileName, selection: $selection) { meeting in
                        MeetingRow(meeting: meeting, overall: feedback.overall(of: meeting))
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
        .onChange(of: model.library.folder) { selection = nil }
    }
}

struct MeetingRow: View {
    let meeting: Meeting
    let overall: Quadrant?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(meeting.title).font(.headline)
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

import CandraCore
import SwiftUI

struct ContentView: View {
    @State private var model = MeetingListModel()

    var body: some View {
        Group {
            if let problem = model.problem {
                ContentUnavailableView("Can't list meetings", systemImage: "folder.badge.questionmark", description: Text(problem))
            } else if model.meetings.isEmpty {
                ContentUnavailableView("No meetings yet", systemImage: "waveform")
            } else {
                List(model.meetings, id: \.fileName) { meeting in
                    MeetingRow(meeting: meeting)
                }
            }
        }
        .frame(minWidth: 480, minHeight: 320)
        .task { model.start() }
    }
}

struct MeetingRow: View {
    let meeting: Meeting

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(meeting.title).font(.headline)
                Text(meeting.date.formatted(date: .complete, time: .shortened))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(meeting.durationText)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

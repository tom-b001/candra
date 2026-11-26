import CandraCore
import SwiftUI

/// One meeting's header and transcript. The file is read and parsed off the main thread, and
/// turns are lazy rows keyed by their position, so a multi-hour meeting opens and scrolls fast.
struct MeetingDetailView: View {
    let library: MeetingLibrary
    /// The meeting as the list shows it (no turns). If that changes (Hex rewrote the header), the
    /// transcript is read again; if it leaves the list, the pane goes back to "Pick a meeting".
    let listed: Meeting
    @State private var opened: (fileName: String, result: Result<Meeting, any Error>)?

    var body: some View {
        Group {
            switch opened?.fileName == listed.fileName ? opened?.result : nil {
            case .success(let meeting):
                TranscriptView(meeting: meeting)
            case .failure(let error):
                ContentUnavailableView("Can't open this meeting", systemImage: "exclamationmark.triangle", description: Text(error.localizedDescription))
            case nil:
                ProgressView().controlSize(.small)
            }
        }
        .task(id: listed) {
            // Copies, so the detached task doesn't capture the view.
            let (library, fileName) = (library, listed.fileName)
            let result = await Task.detached { Result { try library.meeting(fileName: fileName) } }.value
            if !Task.isCancelled { opened = (fileName, result) }
        }
    }
}

struct TranscriptView: View {
    let meeting: Meeting

    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 4) {
                Text(meeting.title).font(.title2.bold())
                Text("\(meeting.date.formatted(date: .complete, time: .shortened)) · \(meeting.durationText)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 12)
            .listRowSeparator(.hidden)

            if let message = meeting.emptyTranscriptMessage {
                Text(message)
                    .foregroundStyle(.secondary)
                    .listRowSeparator(.hidden)
            }

            ForEach(meeting.turns.indices, id: \.self) { index in
                TurnRow(turn: meeting.turns[index])
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .id(meeting.fileName)
    }
}

struct TurnRow: View {
    let turn: Turn

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(turn.timestampText)
                .monospacedDigit()
                .foregroundStyle(.tertiary)
                .frame(width: 60, alignment: .leading)
            Text(turn.speaker.rawValue)
                .fontWeight(.semibold)
                .foregroundStyle(turn.speaker == .you ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .frame(width: 44, alignment: .leading)
            Text(turn.text)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
    }
}

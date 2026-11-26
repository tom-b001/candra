import CandraCore
import SwiftUI

/// One meeting's header, with Analyse, over its transcript and feedback side by side. The file is
/// read and parsed off the main thread, and turns are lazy rows keyed by their position, so a
/// multi-hour meeting opens and scrolls fast.
struct MeetingDetailView: View {
    let library: MeetingLibrary
    let feedback: FeedbackModel
    /// The meeting as the list shows it (no turns). If that changes (Hex rewrote the header), the
    /// transcript is read again; if it leaves the list, the pane goes back to "Pick a meeting".
    let listed: Meeting
    @State private var opened: (fileName: String, result: Result<Meeting, any Error>)?

    var body: some View {
        Group {
            switch opened?.fileName == listed.fileName ? opened?.result : nil {
            case .success(let meeting):
                OpenedMeetingView(meeting: meeting, feedback: feedback)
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

struct OpenedMeetingView: View {
    let meeting: Meeting
    let feedback: FeedbackModel

    var body: some View {
        let state = feedback.state(of: meeting)
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(meeting.title).font(.title2.bold())
                    Text("\(meeting.date.formatted(date: .complete, time: .shortened)) · \(meeting.durationText)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(state.hasFeedbackOrError ? "Analyse again" : "Analyse") { feedback.analyse(meeting) }
                    .disabled(state.isRunning)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 10)
            Divider()
            HStack(spacing: 0) {
                TranscriptView(meeting: meeting, cited: state.citedTimestamps)
                Divider()
                FeedbackPane(
                    state: state,
                    analyse: { feedback.analyse(meeting) },
                    cancel: { feedback.cancel(meeting) }
                )
                .frame(width: 540)
            }
        }
    }
}

struct TranscriptView: View {
    let meeting: Meeting
    /// Offsets of the turns the feedback's moments quote, lightly highlighted.
    let cited: Set<Int>

    var body: some View {
        List {
            if let message = meeting.emptyTranscriptMessage {
                Text(message)
                    .foregroundStyle(.secondary)
                    .listRowSeparator(.hidden)
            }

            ForEach(meeting.turns.indices, id: \.self) { index in
                TurnRow(turn: meeting.turns[index], isCited: meeting.turns[index].speaker == .you && cited.contains(meeting.turns[index].offset))
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .id(meeting.fileName)
    }
}

struct TurnRow: View {
    let turn: Turn
    var isCited = false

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
        .padding(.horizontal, 4)
        .background(isCited ? Color.yellow.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 4))
    }
}

extension AnalysisState {
    var isRunning: Bool {
        if case .running = self { true } else { false }
    }

    var hasFeedbackOrError: Bool {
        switch self {
        case .result, .error: true
        case .idle, .running: false
        }
    }

    /// The timestamps of the moments, when there is feedback.
    var citedTimestamps: Set<Int> {
        if case .result(let feedback) = self { Set(feedback.moments.map(\.timestamp)) } else { [] }
    }
}

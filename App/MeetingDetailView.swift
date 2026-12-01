import AppKit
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
    /// The moment last clicked in the feedback; the transcript scrolls to its line.
    @State private var jump: Jump?
    /// Whether the transcript shows your echoes of the room, for every meeting (kept in `EchoSetting`).
    @State private var showsEchoes = EchoSetting().showsEchoes

    var body: some View {
        let subject = feedback.subject(of: meeting)
        let state = feedback.state(of: meeting, subject: subject)
        let dismissed = state.hasFeedback ? feedback.dismissed(in: meeting, subject: subject) : []
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(meeting.title).font(.title2.bold())
                    Text("\(meeting.date.formatted(date: .complete, time: .shortened)) · \(meeting.durationText)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Spacer()
                SubjectMenu(meeting: meeting, feedback: feedback)
                Button(state.hasFeedbackOrError ? "Analyse again" : "Analyse") { feedback.analyse(meeting, subject: subject) }
                    .buttonStyle(.borderedProminent)
                    .disabled(state.isRunning)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 10)
            Divider()
            HStack(spacing: 0) {
                TranscriptView(
                    meeting: meeting, cited: state.citedTimestamps(without: dismissed), citedSpeaker: subject.speaker,
                    jump: jump,
                    showsEchoes: showsEchoes,
                    showEchoes: {
                        showsEchoes = $0
                        EchoSetting().show($0)
                    })
                Divider()
                FeedbackPane(
                    state: state,
                    subject: subject,
                    saveProblem: feedback.saveProblem(of: meeting, subject: subject),
                    echoNote: meeting.echoNote,
                    selectedMoment: jump?.timestamp,
                    dismissed: dismissed,
                    dismiss: { feedback.dismiss(momentAt: $0, of: meeting, subject: subject) },
                    restore: { feedback.restore(momentAt: $0, of: meeting, subject: subject) },
                    analyse: { feedback.analyse(meeting, subject: subject) },
                    cancel: { feedback.cancel(meeting, subject: subject) },
                    showTime: { jump = Jump(timestamp: $0) }
                )
                .frame(width: 540)
            }
        }
        .onChange(of: meeting.fileName) { jump = nil }
        .onChange(of: subject) { jump = nil }
        .onChange(of: state) { jump = nil }
    }
}

/// Whose feedback the meeting shows: You or Them.
private struct SubjectMenu: View {
    let meeting: Meeting
    let feedback: FeedbackModel

    var body: some View {
        Menu {
            item(.you)
            item(.them)
        } label: {
            Text(feedback.subject(of: meeting).displayName)
        }
        .fixedSize()
        .help("Whose feedback to show")
    }

    private func item(_ subject: AnalysisSubject) -> some View {
        let isChosen = feedback.subject(of: meeting) == subject
        return Toggle(isOn: Binding(get: { isChosen }, set: { _ in feedback.choose(subject, for: meeting) })) {
            if let quadrant = feedback.quadrant(of: meeting, subject: subject) {
                Label { Text(subject.displayName) } icon: { Image(nsImage: quadrant.menuDot) }
            } else {
                Text(subject.displayName)
            }
        }
    }
}

/// A click on a moment or a timestamp. Each click is new, so clicking the same moment again scrolls back to it.
struct Jump: Equatable {
    let timestamp: Int
    let id = UUID()
}

struct TranscriptView: View {
    let meeting: Meeting
    /// Offsets of the turns the feedback's moments quote, lightly highlighted.
    let cited: Set<Int>
    /// Whose turns the moments quote.
    var citedSpeaker: Speaker = .you
    /// The clicked moment or timestamp: its line is scrolled to and highlighted strongly, and shown even if it is a
    /// hidden echo.
    var jump: Jump? = nil
    /// Whether your echoes of the room are shown (dimmed) or hidden.
    var showsEchoes = false
    var showEchoes: (Bool) -> Void = { _ in }

    var body: some View {
        ScrollViewReader { proxy in
            list
                .task(id: jump) {
                    guard let jump, let index = meeting.turnIndex(at: jump.timestamp) else { return }
                    // The list is lazy: rows it hasn't drawn yet have estimated heights, so a far
                    // jump lands off the line. Drawing the rows around it corrects their heights,
                    // so scrolling again lands exactly. SwiftUI can't tell when it has, so a few
                    // passes (two were enough on a 5,000-line meeting). No animation: it would aim
                    // at the estimate.
                    for _ in 0..<3 {
                        proxy.scrollTo(index, anchor: .center)
                        try? await Task.sleep(for: .milliseconds(50))
                        if Task.isCancelled { return }
                    }
                }
        }
    }

    private var list: some View {
        List {
            if let message = meeting.emptyTranscriptMessage {
                Text(message)
                    .foregroundStyle(.secondary)
                    .listRowSeparator(.hidden)
            }

            if let bar = meeting.echoBar(showingEchoes: showsEchoes) {
                HStack(spacing: 4) {
                    Text(bar.text)
                    Text("·")
                    Button(bar.button) { showEchoes(!showsEchoes) }
                        .buttonStyle(.link)
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .listRowSeparator(.hidden)
            }

            let jumped = jump.flatMap { meeting.turnIndex(at: $0.timestamp) }
            ForEach(meeting.shownTurns(showingEchoes: showsEchoes, revealing: jumped), id: \.self) { index in
                let turn = meeting.turns[index]
                let isCited = citedSpeaker == turn.speaker && cited.contains(turn.offset)
                let isSelected = jumped == index
                TurnRow(
                    turn: turn, highlight: isSelected ? .selected : isCited ? .cited : .none,
                    isEcho: meeting.echoes.contains(index))
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .id(meeting.fileName)
    }
}

struct TurnRow: View {
    enum Highlight { case none, cited, selected }

    let turn: Turn
    var highlight = Highlight.none
    /// One of your lines that repeats Them's just before (your mic picked up the room): dimmed slightly.
    var isEcho = false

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
        .opacity(isEcho ? 0.55 : 1)
        .padding(.vertical, 2)
        .padding(.horizontal, 4)
        .background(background, in: RoundedRectangle(cornerRadius: 4))
        .overlay {
            if highlight == .selected {
                RoundedRectangle(cornerRadius: 4).strokeBorder(Color.orange.opacity(0.8), lineWidth: 1.5)
            }
        }
    }

    private var background: Color {
        switch highlight {
        case .none: .clear
        case .cited: .yellow.opacity(0.2)
        case .selected: .yellow.opacity(0.45)
        }
    }
}

extension Quadrant {
    /// A small dot in the quadrant's colour, drawn as an image so a menu keeps its colour.
    var menuDot: NSImage {
        let color = NSColor(color)
        let image = NSImage(size: NSSize(width: 8, height: 8), flipped: false) { rect in
            color.setFill()
            NSBezierPath(ovalIn: rect).fill()
            return true
        }
        image.isTemplate = false
        return image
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

    var hasFeedback: Bool {
        if case .result = self { true } else { false }
    }

    /// The timestamps of the moments not dismissed, when there is feedback.
    func citedTimestamps(without dismissed: Set<Int>) -> Set<Int> {
        if case .result(let feedback) = self { Set(feedback.without(momentsAt: dismissed).moments.map(\.timestamp)) } else { [] }
    }
}

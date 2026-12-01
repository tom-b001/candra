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

    var body: some View {
        let subject = feedback.subject(of: meeting)
        let state = feedback.state(of: meeting, subject: subject)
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
                TranscriptView(meeting: meeting, cited: state.citedTimestamps, citedSpeaker: subject.speaker, jump: jump)
                Divider()
                FeedbackPane(
                    state: state,
                    subject: subject,
                    saveProblem: feedback.saveProblem(of: meeting, subject: subject),
                    selectedMoment: jump?.timestamp,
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

/// Whose feedback the meeting shows: You, Them, the people saved for this meeting, or someone else named in a
/// popover, who is analysed straight away.
private struct SubjectMenu: View {
    let meeting: Meeting
    let feedback: FeedbackModel
    @State private var isNaming = false
    @State private var name = ""

    var body: some View {
        let subject = feedback.subject(of: meeting)
        let people = feedback.people(of: meeting)
        Menu {
            item(.you, title: "You")
            item(.them, title: "Them (1:1)")
            if !people.isEmpty {
                Divider()
                Section("Saved for this meeting") {
                    ForEach(people, id: \.key) { person in
                        item(person, title: person.displayName)
                    }
                }
            }
            Divider()
            Button("Someone else…") {
                name = ""
                isNaming = true
            }
        } label: {
            Text(subject.displayName)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 160)
        }
        .fixedSize()
        .help("Whose feedback to show")
        .popover(isPresented: $isNaming, arrowEdge: .bottom) {
            SomeoneElseForm(name: $name, cancel: { isNaming = false }) {
                let person = AnalysisSubject.named(name)
                isNaming = false
                feedback.choose(person, for: meeting)
                // Someone already analysed for this meeting just shows; Analyse again replaces their feedback.
                if feedback.state(of: meeting, subject: person) == .idle {
                    feedback.analyse(meeting, subject: person)
                }
            }
        }
    }

    private func item(_ subject: AnalysisSubject, title: String) -> some View {
        let isChosen = feedback.subject(of: meeting).key == subject.key
        return Toggle(isOn: Binding(get: { isChosen }, set: { _ in feedback.choose(subject, for: meeting) })) {
            if let quadrant = feedback.quadrant(of: meeting, subject: subject) {
                Label { Text(title) } icon: { Image(nsImage: quadrant.menuDot) }
            } else {
                Text(title)
            }
        }
    }
}

private struct SomeoneElseForm: View {
    @Binding var name: String
    let cancel: () -> Void
    let analyse: () -> Void
    @FocusState private var isFocused: Bool

    private var isEmpty: Bool { name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Analyse someone else").font(.headline)
            Text("Name a person or role from the meeting (for example *Alex* or *the reviewer*). Saved separately from your own feedback.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            TextField("Name or role", text: $name)
                .textFieldStyle(.roundedBorder)
                .focused($isFocused)
            HStack {
                Spacer()
                Button("Cancel", action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button("Analyse", action: analyse)
                    .keyboardShortcut(.defaultAction)
                    .disabled(isEmpty)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .frame(width: 290)
        .onAppear { isFocused = true }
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
    /// Whose turns the moments quote; nil when they may quote anyone's.
    var citedSpeaker: Speaker? = .you
    /// The clicked moment or timestamp: its line is scrolled to and highlighted strongly.
    var jump: Jump? = nil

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

            ForEach(meeting.turns.indices, id: \.self) { index in
                let turn = meeting.turns[index]
                let isCited = (citedSpeaker.map { $0 == turn.speaker } ?? true) && cited.contains(turn.offset)
                let isSelected = jump.flatMap { meeting.turnIndex(at: $0.timestamp) } == index
                TurnRow(turn: turn, highlight: isSelected ? .selected : isCited ? .cited : .none)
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

extension AnalysisSubject {
    /// The speaker whose turns this subject's moments quote; nil for a named person, who may be under either label.
    var speaker: Speaker? {
        switch self {
        case .you: .you
        case .them: .them
        case .named: nil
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

    /// The timestamps of the moments, when there is feedback.
    var citedTimestamps: Set<Int> {
        if case .result(let feedback) = self { Set(feedback.moments.map(\.timestamp)) } else { [] }
    }
}

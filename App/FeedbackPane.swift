import AppKit
import CandraCore
import SwiftUI

/// The feedback column beside the transcript: what to do before any analysis, the run in progress,
/// the feedback, or why there is none.
struct FeedbackPane: View {
    let state: AnalysisState
    /// Whose feedback it is.
    var subject: AnalysisSubject = .you
    /// Why the feedback shown wasn't saved, if it wasn't.
    var saveProblem: String? = nil
    /// How many of your lines were left out as echoes of the room, shown quietly above your feedback.
    var echoNote: String? = nil
    /// The timestamp of the moment last clicked.
    var selectedMoment: Int? = nil
    /// The places of the moments dismissed as invalid.
    var dismissed: Set<Int> = []
    var dismiss: (Int) -> Void = { _ in }
    var restore: (Int) -> Void = { _ in }
    let analyse: () -> Void
    let cancel: () -> Void
    /// Scrolls the transcript to the line at a timestamp (a moment's, or one written in the text).
    var showTime: (Int) -> Void = { _ in }

    var body: some View {
        ScrollViewReader { proxy in
            content(scrollTo: { number in
                withAnimation(.easeInOut(duration: 0.3)) { proxy.scrollTo(MomentID(number: number), anchor: .top) }
            })
        }
    }

    private func content(scrollTo: @escaping (Int) -> Void) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if subject != .you {
                    SubjectBanner(subject: subject)
                }
                switch state {
                case .idle:
                    Card {
                        Text(subject.idleMessage)
                            .foregroundStyle(.secondary)
                    }
                case .running(let since):
                    RunningCard(since: since, cancel: cancel)
                case .result(let feedback):
                    if let saveProblem {
                        Label(saveProblem, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                    if subject == .you, let echoNote {
                        Text(echoNote)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    FeedbackView(
                        feedback: feedback, subject: subject, selectedMoment: selectedMoment, dismissed: dismissed,
                        dismiss: dismiss, restore: restore, showTime: showTime, scrollToMoment: scrollTo)
                case .error(let message):
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(message)
                            if !AnalysisError.nothingToAnalyseMessages.contains(message) {
                                Button("Analyse again", action: analyse)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(.background.secondary)
        .environment(\.openURL, OpenURLAction { url in
            guard let seconds = LinkedText.seconds(in: url) else { return .systemAction }
            showTime(seconds)
            return .handled
        })
    }
}

/// "Feedback for Them", so Them's feedback is never mistaken for yours.
private struct SubjectBanner: View {
    let subject: AnalysisSubject

    var body: some View {
        HStack {
            Text("Feedback for \(subject.displayName)")
                .fontWeight(.medium)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(.quaternary.opacity(0.7), in: Capsule())
            Spacer()
            Text("Saved separately from yours")
                .foregroundStyle(.secondary)
        }
        .font(.callout)
    }
}

private extension AnalysisSubject {
    var idleMessage: LocalizedStringKey {
        switch self {
        case .you: "No feedback yet. Press **Analyse** to get candor feedback on how you showed up."
        case .them: "No feedback for them yet. Press **Analyse** to get candor feedback on how they showed up."
        }
    }
}

private extension AnalysisError {
    /// The errors no second run can change: there is nothing in the meeting to analyse.
    static let nothingToAnalyseMessages: Set<String> = Set(
        [AnalysisError.nothingOfYoursToAnalyse, .nothingOfTheirsToAnalyse].map(\.localizedDescription))
}

private struct RunningCard: View {
    let since: Date
    let cancel: () -> Void

    var body: some View {
        Card {
            VStack(spacing: 14) {
                ProgressView()
                TimelineView(.periodic(from: since, by: 1)) { context in
                    let elapsed = Duration.seconds(max(0, Int(context.date.timeIntervalSince(since))))
                    Text("Analysing… \(elapsed.formatted(.time(pattern: .minuteSecond)))")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Button("Cancel", action: cancel)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 60)
        }
    }
}

/// What a moment's card is called to the scroll view.
private struct MomentID: Hashable {
    let number: Int
}

struct FeedbackView: View {
    let feedback: Feedback
    var subject: AnalysisSubject = .you
    var selectedMoment: Int? = nil
    /// The places of the moments dismissed as invalid: left out of the list, the 2×2 and the verdict.
    var dismissed: Set<Int> = []
    var dismiss: (Int) -> Void = { _ in }
    var restore: (Int) -> Void = { _ in }
    var showTime: (Int) -> Void = { _ in }
    /// Scrolls the list to the card of the moment with this number (its place, from 1).
    var scrollToMoment: (Int) -> Void = { _ in }
    @State private var showsDismissed = false

    var body: some View {
        let judged = feedback.without(momentsAt: dismissed)
        Card {
            if judged.moments.isEmpty {
                Text(Feedback.nothingLeftToJudge)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    QuadrantBadge(quadrant: judged.verdict)
                    HStack(alignment: .top, spacing: 22) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(judged.headline(for: subject))
                                .font(.title3.bold())
                                .fixedSize(horizontal: false, vertical: true)
                            Text(judged.breakdownText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            LinkedText(feedback.overall.summary)
                                .fixedSize(horizontal: false, vertical: true)
                            ReliabilityView(feedback: feedback)
                                .padding(.top, 6)
                        }
                        .padding(.top, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        QuadrantPlotView(plot: QuadrantPlot(feedback, dismissed: dismissed), pick: { dot in
                            showTime(dot.selection)
                            scrollToMoment(dot.number)
                        })
                    }
                    .padding(.top, 12)
                }
            }
        }

        HStack(alignment: .firstTextBaseline) {
            Text("Moments").font(.headline)
            Spacer()
            if let note = Feedback.dismissedText(dismissed.count) {
                Text(note).foregroundStyle(.secondary)
                Text(verbatim: "·").foregroundStyle(.tertiary)
                Button(showsDismissed ? "Hide" : "Show") { showsDismissed.toggle() }
                    .buttonStyle(.link)
            }
        }
        .font(.callout)
        .padding(.top, 4)
        .onChange(of: dismissed.isEmpty) { _, none in
            if none { showsDismissed = false }
        }
        ForEach(feedback.moments.indices.filter { showsDismissed || !dismissed.contains($0) }, id: \.self) { index in
            let moment = feedback.moments[index]
            MomentView(
                moment: moment, number: index + 1, isSelected: moment.selection == selectedMoment,
                isDismissed: dismissed.contains(index), dismiss: { dismiss(index) }, restore: { restore(index) }
            ) {
                showTime(moment.selection)
            }
            .id(MomentID(number: index + 1))
        }

        Text("Tips").font(.headline).padding(.top, 4)
        VStack(alignment: .leading, spacing: 4) {
            ForEach(feedback.tips.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("•")
                    LinkedText(feedback.tips[index])
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }

        LinkedText(feedback.cantShow)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(.secondary)
            .padding(.top, 8)
    }
}

/// "Reliability: Medium" on one line; why, and the meeting type, are a click away.
private struct ReliabilityView: View {
    let feedback: Feedback
    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 4) {
                LinkedText(feedback.reliability.note)
                LinkedText("Meeting type: \(feedback.meetingType)")
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
        } label: {
            Text("Reliability: \(feedback.reliability.level.rawValue)")
        }
        .foregroundStyle(.secondary)
    }
}

/// A moment, as a button: clicking it scrolls the transcript to the line it quotes. A quiet button in its corner (on
/// hover) or its context menu dismisses it as invalid; a dismissed one, when shown, is faded and can be restored.
private struct MomentView: View {
    let moment: Moment
    /// Its place in the list, as on its dot in the 2×2.
    let number: Int
    let isSelected: Bool
    var isDismissed = false
    var dismiss: () -> Void = {}
    var restore: () -> Void = {}
    let show: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: show) { content }
            .buttonStyle(.plain)
            .help("Show in the transcript")
            .opacity(isDismissed ? 0.45 : 1)
            .overlay(alignment: .topTrailing) {
                if isDismissed {
                    Button("Restore", action: restore)
                        .controlSize(.small)
                        .padding(8)
                } else if isHovered {
                    Button(action: dismiss) {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(5)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Dismiss this moment as invalid")
                    .padding(6)
                }
            }
            .contextMenu {
                if isDismissed {
                    Button("Restore Moment", action: restore)
                } else {
                    Button("Dismiss Moment", action: dismiss)
                }
            }
            .onHover { hovering in
                isHovered = hovering
                if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
            // Dismissing removes the card under the pointer, which may never get the hover's end.
            .onDisappear {
                if isHovered { NSCursor.pop() }
            }
    }

    private var content: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 2)
                .fill(moment.quadrant.color)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(verbatim: "\(number)")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 16, height: 16)
                        .background(moment.quadrant.color, in: Circle())
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.left").font(.caption.weight(.semibold))
                        Text(moment.timestampText).monospacedDigit()
                    }
                    .foregroundStyle(.tint)
                    QuadrantBadge(quadrant: moment.quadrant)
                }
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(moment.quadrant.color.opacity(0.6))
                        .frame(width: 2)
                    LinkedText("“\(moment.quote)”")
                        .italic()
                        .foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Why")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                    LinkedText(moment.why)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                if let pointer = moment.pointer {
                    (Text("Pointer: ").bold() + Text(verbatim: pointer))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Quadrant.radicalCandor.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
        }
        .padding(6)
        .background(
            isSelected ? AnyShapeStyle(Color.yellow.opacity(0.2)) : isHovered ? AnyShapeStyle(.quaternary.opacity(0.6)) : AnyShapeStyle(.clear),
            in: RoundedRectangle(cornerRadius: 8)
        )
        .contentShape(Rectangle())
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Text whose timestamps ("02:10", "1:02:05") are links to that line in the transcript.
struct LinkedText: View {
    private static let scheme = "candra-time"
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        var linked = AttributedString(text)
        for mention in Meeting.timestampMentions(in: text) {
            let start = text.distance(from: text.startIndex, to: mention.range.lowerBound)
            let length = text.distance(from: mention.range.lowerBound, to: mention.range.upperBound)
            let lower = linked.index(linked.startIndex, offsetByCharacters: start)
            let range = lower..<linked.index(lower, offsetByCharacters: length)
            linked[range].link = URL(string: "\(Self.scheme):\(mention.seconds)")
            linked[range].underlineStyle = .single
        }
        return Text(linked)
    }

    /// The seconds a link made here points at.
    static func seconds(in url: URL) -> Int? {
        url.scheme == scheme ? Int(url.absoluteString.dropFirst(scheme.count + 1)) : nil
    }
}

struct QuadrantBadge: View {
    let quadrant: Quadrant

    var body: some View {
        Text(quadrant.title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 2)
            .background(quadrant.color, in: Capsule())
    }
}

private struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
    }
}

extension Quadrant {
    var color: Color {
        switch self {
        case .radicalCandor: Color(red: 0.18, green: 0.62, blue: 0.36)
        case .ruinousEmpathy: Color(red: 0.85, green: 0.59, blue: 0.17)
        case .obnoxiousAggression: Color(red: 0.82, green: 0.27, blue: 0.23)
        case .manipulativeInsincerity: Color(red: 0.54, green: 0.33, blue: 0.78)
        }
    }
}

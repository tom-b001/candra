import Foundation
import Testing

@testable import CandraCore

struct AnalysisSubjectTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "subjects-\(UUID().uuidString)")
    let meeting = AnalystTests.meeting
    let feedback = try! Analyst.feedback(from: AnalystTests.answer, for: AnalystTests.meeting)

    /// Feedback whose one moment is in this quadrant, so it is the verdict.
    private func feedback(_ quadrant: Quadrant) -> Feedback {
        let (care, challenge) =
            switch quadrant {
            case .radicalCandor: (0.8, 0.8)
            case .ruinousEmpathy: (0.8, 0.2)
            case .obnoxiousAggression: (0.2, 0.8)
            case .manipulativeInsincerity: (0.2, 0.2)
            }
        return Feedback(
            overall: .init(headline: "h", summary: "s"), reliability: feedback.reliability, meetingType: "x",
            moments: [Moment(timestamp: 135, quote: "q", quadrant: quadrant, why: "w", care: care, challenge: challenge)],
            tips: feedback.tips, cantShow: "c")
    }

    @Test func eachSubjectHasItsOwnFile() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = FeedbackStore(folder: folder)
        try store.save(feedback, fileName: "a.md")
        try store.save(feedback, fileName: "a.md", subject: .them)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == ["a.md.json", "a.md.them.json"])
    }

    @Test func aMomentMustBeAtAnAllowedTurn() throws {
        let atYou = AnalystTests.answer
        let atThem = AnalystTests.answer.replacingOccurrences(of: "\"timestamp\":130", with: "\"timestamp\":135")
            .replacingOccurrences(of: "\"timestamp\":300", with: "\"timestamp\":135")
        #expect(throws: AnalysisError.self) { try Analyst.feedback(from: atYou, for: meeting, subject: .them) }
        #expect(throws: AnalysisError.self) { try Analyst.feedback(from: atThem, for: meeting) }
        _ = try Analyst.feedback(from: atThem, for: meeting, subject: .them)
    }

    @Test func promptForThemAllowsOnlyTheirTimes() {
        let prompt = Analyst.prompt(for: meeting, subject: .them)
        #expect(prompt.contains("Allowed moment timestamps (seconds): 135\n"))
        #expect(prompt.contains("give \"Them\" feedback"))
        #expect(!prompt.contains("give the speaker \"You\""))
    }

    @Test func promptForThemTreatsThemAsOnePersonCalledTheyNotThem() {
        let prompt = Analyst.prompt(for: meeting, subject: .them)
        #expect(prompt.contains("one person"))
        #expect(!prompt.contains("merged"))
        #expect(!prompt.contains("more than one speaker"))
        #expect(prompt.contains("\"they\", \"them\" and \"their\""))
        #expect(prompt.contains("never \"Them\" as a name"))
        #expect(!prompt.contains("Them's"))
        #expect(prompt.contains("at their own behaviour"))
        #expect(prompt.contains("of one of their turns"))
    }

    @Test("S1 the your-side prompt calls the recorder you, never You's") func promptForYouSpeaksToTheRecorderAsYou() {
        let prompt = Analyst.prompt(for: meeting)
        #expect(prompt.contains("call the recorder \"you\" and \"your\", never \"You\" or \"You's\" as a name"))
        #expect(prompt.contains("Never use \"Them\" as a name"))
        #expect(prompt.contains("at the recorder's own behaviour"))
        #expect(prompt.contains("of one of the recorder's turns"))
        #expect(!prompt.contains("You's lines"))
    }

    @Test("S2 the their-side prompt calls them they and the recorder you, with no orders") func promptForThemReportsToTheRecorderAsYouWithoutOrders() {
        let prompt = Analyst.prompt(for: meeting, subject: .them)
        #expect(prompt.contains("call the recorder \"you\" and \"your\", never \"You\" or \"You's\" as a name"))
        #expect(prompt.contains("could have asked what you meant"))
        #expect(prompt.contains("never orders addressed to them"))
        #expect(!prompt.contains("of You's"))
        #expect(!prompt.contains("You's own"))
        #expect(!prompt.contains("try next time"))
        #expect(!prompt.contains("what to do instead"))
    }

    @Test func promptForYouIsAsItWas() {
        #expect(Analyst.prompt(for: meeting).contains("give the speaker \"You\" feedback on how they showed up."))
    }

    @Test func nothingIsAskedWhenTheSubjectSaidNothing() async {
        let onlyYou = Meeting(
            fileName: "m.md", title: "t", date: Date(), duration: 60, turns: [Turn(speaker: .you, offset: 1, text: "hi")])
        let nobody = Meeting(fileName: "n.md", title: "t", date: Date(), duration: 60)
        let analyst = Analyst(command: ["/usr/bin/false"])
        await #expect(throws: AnalysisError.nothingOfTheirsToAnalyse) { try await analyst.analyse(onlyYou, subject: .them) }
        await #expect(throws: AnalysisError.nothingOfYoursToAnalyse) { try await analyst.analyse(nobody) }
    }

    @Test func aSessionKeepsEachSubjectApartAndOnlyYouIsOverall() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = FeedbackStore(folder: folder)
        let session = AnalysisSession(store: store)
        try store.save(feedback(.ruinousEmpathy), fileName: meeting.fileName, subject: .them)
        #expect(session.overall(of: meeting) == nil)
        #expect(session.overall(of: meeting, subject: .them) == .ruinousEmpathy)
    }
}

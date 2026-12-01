import CandraDSL
import Testing

final class AnalyseSomeoneElseSpecs {
    let (hex, you, agent) = worldWithAgent()

    private func thursdayMeeting() {
        hex.hasMeeting(on: "Thursday", at: "15:00", saying: [
            .you("Here is where we stand.", at: "00:10"),
            .them("This is not good enough.", at: "00:25"),
            .them("Let's focus on two priorities.", at: "00:40"),
            .you("I'll send the plan.", at: "00:55"),
        ])
    }

    @Test("S1 analysing Them cites Them's turns and rejects a moment where only You spoke")
    func s1() async throws {
        thursdayMeeting()
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "15:00")

        agent.willAnswer(
            overall: .obnoxiousAggression, reliability: .medium, meetingType: "1:1",
            moments: [
                .moment(at: "00:10", quote: "where we stand", quadrant: .radicalCandor, why: "Opens clearly"),
                .moment(at: "00:25", quote: "not good enough", quadrant: .obnoxiousAggression, why: "Blunt"),
            ],
            tips: ["Say what is good", "Name what would be enough"])
        await you.analyseThem()
        agent.wasToldMomentsMayOnlyBeAt(["00:25", "00:40"])
        you.areToldAnswerWasRejected(mentioning: "00:10")
        you.seeNoFeedback()

        agent.willAnswer(
            overall: .obnoxiousAggression, reliability: .medium, meetingType: "1:1",
            moments: [
                .moment(at: "00:25", quote: "not good enough", quadrant: .obnoxiousAggression, why: "Blunt"),
                .moment(at: "00:40", quote: "two priorities", quadrant: .radicalCandor, why: "Gives direction"),
            ],
            tips: ["Say what is good", "Name what would be enough"])
        await you.analyseThem()
        you.seeMoments([
            .moment(at: "00:25", quote: "not good enough", quadrant: .obnoxiousAggression),
            .moment(at: "00:40", quote: "two priorities", quadrant: .radicalCandor),
        ])
    }

    @Test("S2 analysing Them in a meeting where only You spoke says there is nothing of theirs and does not call the AI")
    func s2() async throws {
        hex.hasMeeting(on: "Thursday", at: "15:00", saying: [
            .you("Thinking out loud.", at: "00:10"),
            .you("Still going.", at: "00:30"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "15:00")

        await you.analyseThem()
        you.areToldNothingOfTheirsToAnalyse()
        agent.wasNotCalled()
    }

    @Test("S3 analysing a named person names them to the AI and accepts a moment at any turn")
    func s3() async throws {
        thursdayMeeting()
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "15:00")

        agent.willAnswer(
            overall: .radicalCandor, reliability: .low, meetingType: "group call",
            moments: [
                .moment(at: "00:10", quote: "where we stand", quadrant: .radicalCandor, why: "Echoed onto You"),
                .moment(at: "00:40", quote: "two priorities", quadrant: .radicalCandor, why: "Gives direction"),
            ],
            tips: ["Say what is good", "Name what would be enough"])
        await you.analyse(person: "Alex")
        agent.wasToldToFocusOn("Alex")
        you.seeMoments([
            .moment(at: "00:10", quote: "where we stand", quadrant: .radicalCandor),
            .moment(at: "00:40", quote: "two priorities", quadrant: .radicalCandor),
        ])
    }

    @Test("S4 analysing You, Alex and Sam keeps all three saved separately across relaunch")
    func s4() async throws {
        thursdayMeeting()
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "15:00")
        await analyseAsYou(.radicalCandor)
        await analyse(person: "Sam", as: .ruinousEmpathy)
        await analyse(person: "Alex", as: .obnoxiousAggression)
        await analyseThem(as: .manipulativeInsincerity)

        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "15:00")
        you.seeOverall(.radicalCandor)
        you.seeSavedPeople(["Alex", "Sam"])
        you.switchesTo(person: "Alex")
        you.seeOverall(.obnoxiousAggression)
        you.switchesTo(person: "Sam")
        you.seeOverall(.ruinousEmpathy)
        you.switchesToThem()
        you.seeOverall(.manipulativeInsincerity)
    }

    @Test("S5 the list marks a meeting only for You, and analysing someone else leaves that mark alone")
    func s5() async throws {
        thursdayMeeting()
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "15:00")

        await analyseThem(as: .obnoxiousAggression)
        await analyse(person: "Alex", as: .ruinousEmpathy)
        you.seeMeetingNotMarked(on: "Thursday", at: "15:00")

        await analyseAsYou(.radicalCandor)
        you.seeMeetingMarkedAnalysed(on: "Thursday", at: "15:00", as: .radicalCandor)

        await analyse(person: "Sam", as: .manipulativeInsincerity)
        you.seeMeetingMarkedAnalysed(on: "Thursday", at: "15:00", as: .radicalCandor)
    }

    @Test("S6 re-analysing Alex replaces only Alex's saved feedback")
    func s6() async throws {
        thursdayMeeting()
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "15:00")
        await analyseAsYou(.radicalCandor)
        await analyse(person: "Alex", as: .obnoxiousAggression)
        await analyse(person: "Sam", as: .ruinousEmpathy)

        await analyse(person: "Alex", as: .manipulativeInsincerity)

        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "15:00")
        you.seeOverall(.radicalCandor)
        you.switchesTo(person: "Alex")
        you.seeOverall(.manipulativeInsincerity)
        you.switchesTo(person: "Sam")
        you.seeOverall(.ruinousEmpathy)
    }

    private func answer(overall: Quadrant) {
        agent.willAnswer(
            overall: overall, reliability: .medium, meetingType: "group call",
            moments: [
                .moment(at: "00:25", quote: "not good enough", quadrant: overall, why: "Shows it"),
                .moment(at: "00:40", quote: "two priorities", quadrant: overall, why: "Shows it"),
            ],
            tips: ["Say what is good", "Name what would be enough"])
    }

    private func analyseAsYou(_ overall: Quadrant) async {
        agent.willAnswer(
            overall: overall, reliability: .medium, meetingType: "group call",
            moments: [
                .moment(at: "00:10", quote: "where we stand", quadrant: overall, why: "Shows it"),
                .moment(at: "00:55", quote: "send the plan", quadrant: overall, why: "Shows it"),
            ],
            tips: ["Say what is good", "Name what would be enough"])
        you.switchesToYou()
        await you.analyseTheMeeting()
    }

    private func analyseThem(as overall: Quadrant) async {
        answer(overall: overall)
        await you.analyseThem()
    }

    private func analyse(person: String, as overall: Quadrant) async {
        answer(overall: overall)
        await you.analyse(person: person)
    }
}

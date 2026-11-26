import CandraDSL
import Testing

final class GetCandorFeedbackSpecs {
    let (hex, you, agent) = worldWithAgent()

    @Test("S1 analysing a meeting gives the overall result, moments and tips, and no score")
    func s1() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "Keep it."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
        you.seeMoments([
            .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor),
            .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor),
        ])
        you.seeTips(2)
        you.seeNoScore()
    }

    @Test("S2 opening a meeting does not call the AI")
    func s2() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30")
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        agent.wasNotCalled()
    }

    @Test("S3 analysing gives the AI the meeting's turns")
    func s3() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "Keep it."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        agent.wasGivenTheMeeting(saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
    }

    @Test("S4 a meeting where only Them spoke has nothing of yours to analyse, and the AI is not called")
    func s4() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [.them("Status update.", at: "00:20")])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.areToldNothingOfYoursToAnalyse()
        agent.wasNotCalled()
        you.seeNoFeedback()
    }

    @Test("S5 an agent that fails is reported with its error, and shows no feedback")
    func s5() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30")
        agent.willFail(saying: "model overloaded")
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.areToldAnalysisFailed(mentioning: "model overloaded")
        you.seeNoFeedback()
    }

    @Test("S6 an answer that isn't JSON is reported as unusable, and shows no feedback")
    func s6() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswerWith("Sure! Here is my feedback on your meeting.")
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.areToldAnswerWasRejected(mentioning: "JSON")
        you.seeNoFeedback()
    }

    @Test("S7 a moment at a time You didn't speak rejects the whole answer")
    func s7() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:15", quote: "Friday.", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "Keep it."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.areToldAnswerWasRejected(mentioning: "02:15")
        you.seeNoFeedback()
    }

    @Test("S8 an answer with only one moment is rejected")
    func s8() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "Keep it."),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.areToldAnswerWasRejected(mentioning: "1 moments")
        you.seeNoFeedback()
    }

    @Test("S9 a moment with no quote is rejected")
    func s9() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "Keep it."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.areToldAnswerWasRejected(mentioning: "no quote")
        you.seeNoFeedback()
    }

    @Test("S10 a valid answer wrapped in a code fence still gives the feedback")
    func s10() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "Keep it."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"],
            inACodeFence: true)
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
        you.seeMoments([
            .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor),
            .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor),
        ])
    }

    @Test("S11 feedback is still there after opening another meeting and coming back")
    func s11() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        hex.hasMeeting(on: "Wednesday", at: "14:00")
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "Keep it."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.opensMeeting(on: "Wednesday", at: "14:00")
        you.seeNoFeedback()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
        you.seeMoments([
            .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor),
            .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor),
        ])
        agent.wasCalledTimes(1)
    }

    @Test("S12 analysing again replaces the feedback with the AI's new answer")
    func s12() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "Keep it."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        agent.willAnswer(
            overall: .ruinousEmpathy, reliability: .medium, meetingType: "status",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .ruinousEmpathy,
                        why: "Too soft", pointer: "Say the date."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Name the date", "Say what you need", "Pause for the answer"])
        await you.analyseTheMeeting()
        you.seeOverall(.ruinousEmpathy, reliability: .medium, meetingType: "status")
        you.seeMoments([
            .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .ruinousEmpathy),
            .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor),
        ])
        you.seeTips(3)
    }

    @Test("S19 the AI is told exactly the times You spoke as the only ones a moment may use")
    func s19() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "Keep it."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        agent.wasToldMomentsMayOnlyBeAt(["02:10", "04:30"])
    }

    @Test("S15 a moment with a pointer shows it")
    func s15() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .ruinousEmpathy, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .ruinousEmpathy,
                        why: "Too soft", pointer: "Name the date yourself."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership"),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.seeMoment(at: "02:10", withPointer: "Name the date yourself.")
    }

    @Test("S16 a moment with no pointer is accepted and shows none")
    func s16() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring"),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership"),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.seeNoPointer(onMomentAt: "02:10")
    }

    @Test("S17 a moment with a blank pointer rejects the whole answer")
    func s17() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        agent.willAnswer(
            overall: .radicalCandor, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .radicalCandor,
                        why: "Specific and caring", pointer: "  "),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership"),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.areToldAnswerWasRejected(mentioning: "pointer")
        you.seeNoFeedback()
    }
}

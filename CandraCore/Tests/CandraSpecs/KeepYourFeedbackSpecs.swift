import CandraDSL
import Testing

final class KeepYourFeedbackSpecs {
    let (hex, you, agent) = worldWithAgent()

    @Test("S1 feedback is still there after quitting and reopening Candra")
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
        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
        agent.wasCalledTimes(1)
    }

    @Test("S2 after reopening Candra the list marks the analysed meeting with its overall quadrant")
    func s2() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Can we agree a date?", at: "02:10"), .them("Friday.", at: "02:15"),
            .you("I'll write it up", at: "04:30"),
        ])
        hex.hasMeeting(on: "Friday", at: "11:00")
        agent.willAnswer(
            overall: .ruinousEmpathy, reliability: .high, meetingType: "1:1",
            moments: [
                .moment(at: "02:10", quote: "Can we agree a date?", quadrant: .ruinousEmpathy,
                        why: "Too soft", pointer: "Say the date."),
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Name the date", "Say what you need"])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        try await you.quitsAndReopensCandra()
        you.seeMeetingMarkedAnalysed(on: "Thursday", at: "09:30", as: .ruinousEmpathy)
        you.seeMeetingNotMarked(on: "Friday", at: "11:00")
    }

    @Test("S3 the list marks a meeting as soon as its analysis finishes")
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
        you.seeMeetingNotMarked(on: "Thursday", at: "09:30")
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.seeMeetingMarkedAnalysed(on: "Thursday", at: "09:30", as: .radicalCandor)
    }

    @Test("S4 analysing again replaces the saved feedback")
    func s4() async throws {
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
            tips: ["Name the date", "Say what you need"])
        await you.analyseTheMeeting()
        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeOverall(.ruinousEmpathy, reliability: .medium, meetingType: "status")
    }

    @Test("S5 a failed re-run leaves the saved feedback, which is back after a relaunch")
    func s5() async throws {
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
        agent.willFail(saying: "model overloaded")
        await you.analyseTheMeeting()
        you.areToldAnalysisFailed(mentioning: "model overloaded")
        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
    }

    @Test("S6 a damaged saved file shows no feedback, and Analyse overwrites it")
    func s6() async throws {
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
        you.savedFeedbackIsDamaged(forMeetingOn: "Thursday", at: "09:30")
        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeNoFeedback()
        await you.analyseTheMeeting()
        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
    }

    @Test("S7 feedback for a transcript removed from Hex is kept but the meeting isn't listed")
    func s7() async throws {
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
        hex.removesMeeting(on: "Thursday", at: "09:30")
        try await you.quitsAndReopensCandra()
        await you.seeMeetings([])
        you.seeSavedFeedbackFile(forMeetingOn: "Thursday", at: "09:30")
    }

    @Test("S8 feedback that can't be saved still shows, says so, and isn't there after a relaunch")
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
                .moment(at: "04:30", quote: "I'll write it up", quadrant: .radicalCandor,
                        why: "Takes ownership", pointer: "Keep it."),
            ],
            tips: ["Ask what stops them", "Agree the follow-up date"])
        you.feedbackCannotBeSaved()
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.analyseTheMeeting()
        you.seeOverall(.radicalCandor, reliability: .high, meetingType: "1:1")
        you.areToldFeedbackWasNotSaved()
        you.seeNoSavedFeedbackFile(forMeetingOn: "Thursday", at: "09:30")
        try await you.quitsAndReopensCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeNoFeedback()
    }
}

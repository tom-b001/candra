import CandraDSL
import Testing

final class ReadAMeetingSpecs {
    let (hex, you) = world()

    @Test("S1 an opened meeting shows its title, date, start time and duration")
    func s1() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Weekly 1:1")
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeOpenMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Weekly 1:1")
    }

    @Test("S2 an opened meeting shows each turn's speaker, timestamp and text in order")
    func s2() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Morning", at: "00:11"), .them("Morning. Morning", at: "00:23"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeTranscript([.you("Morning", at: "00:11"), .them("Morning. Morning", at: "00:23")])
    }

    @Test("S3 turns by the same speaker stay separate")
    func s3() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("Morning", at: "00:11"), .you("Morning again", at: "00:21"), .them("Morning", at: "00:23"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeTranscript([
            .you("Morning", at: "00:11"), .you("Morning again", at: "00:21"), .them("Morning", at: "00:23"),
        ])
    }

    @Test("S4 a turn's line breaks are kept")
    func s4() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [
            .you("First line\nSecond line\n\nAfter a gap", at: "00:11"), .them("Ok", at: "00:40"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeTranscript([
            .you("First line\nSecond line\n\nAfter a gap", at: "00:11"), .them("Ok", at: "00:40"),
        ])
    }

    @Test("S5 a turn at one hour or later shows its timestamp as h:mm:ss")
    func s5() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", lasting: "1:30:00", saying: [
            .you("Nearly there", at: "59:59"), .them("Past the hour", at: "1:02:03"),
        ])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeTranscript([.you("Nearly there", at: "59:59"), .them("Past the hour", at: "1:02:03")])
    }

    @Test("S6 a meeting with no turns says nothing was said")
    func s6() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", saying: [])
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeNothingWasSaid()
    }
}

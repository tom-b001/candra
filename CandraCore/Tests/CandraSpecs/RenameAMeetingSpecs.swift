import CandraDSL
import Testing

final class RenameAMeetingSpecs {
    let (hex, you) = world()

    @Test("S1 a renamed meeting shows its new name in the list and the detail, and keeps it after restarting Candra")
    func s1() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Meeting")
        try await you.openCandra()
        you.renamesMeeting(on: "Thursday", at: "09:30", to: "Weekly 1:1 with Sam")
        you.seeMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Weekly 1:1 with Sam")
        you.opensMeeting(on: "Thursday", at: "09:30")
        you.seeOpenMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Weekly 1:1 with Sam")
        try await you.quitsAndReopensCandra()
        you.seeMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Weekly 1:1 with Sam")
    }

    @Test("S2 renaming leaves the Hex folder exactly as Hex saved it")
    func s2() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", titled: "Meeting")
        try await you.openCandra()
        you.renamesMeeting(on: "Thursday", at: "09:30", to: "Weekly 1:1 with Sam")
        you.seeMeeting(on: "Thursday", at: "09:30", lasting: "30:00", titled: "Weekly 1:1 with Sam")
        try await you.quitsAndReopensCandra()
        hex.seeTranscriptsUntouched()
    }

    @Test("S3 a blank name or Reset to Hex name brings back the Hex title")
    func s3() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Meeting")
        hex.hasMeeting(on: "Friday", at: "11:00", lasting: "10:00", titled: "Stand-up")
        try await you.openCandra()
        you.renamesMeeting(on: "Thursday", at: "09:30", to: "Weekly 1:1 with Sam")
        you.renamesMeeting(on: "Friday", at: "11:00", to: "Daily")
        you.seeMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Weekly 1:1 with Sam")
        you.seeMeeting(on: "Friday", at: "11:00", lasting: "10:00", titled: "Daily")
        you.renamesMeeting(on: "Thursday", at: "09:30", to: "   ")
        you.resetsMeetingName(on: "Friday", at: "11:00")
        you.seeMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Meeting")
        you.seeMeeting(on: "Friday", at: "11:00", lasting: "10:00", titled: "Stand-up")
        try await you.quitsAndReopensCandra()
        you.seeMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Meeting")
        you.seeMeeting(on: "Friday", at: "11:00", lasting: "10:00", titled: "Stand-up")
    }
}

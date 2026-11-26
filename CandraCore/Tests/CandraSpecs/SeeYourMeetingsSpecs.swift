import CandraDSL
import Testing

final class SeeYourMeetingsSpecs {
    let (hex, you) = world()

    @Test("S1 an empty Hex folder shows no meetings")
    func s1() async throws {
        hex.hasNoMeetings()
        try await you.openCandra()
        you.seeNoMeetings()
    }

    @Test("S2 meetings are listed newest first")
    func s2() async throws {
        hex.hasMeeting(on: "Tuesday", at: "14:00")
        hex.hasMeeting(on: "Thursday", at: "09:30")
        hex.hasMeeting(on: "Thursday", at: "15:00")
        try await you.openCandra()
        await you.seeMeetings(["Thursday 15:00", "Thursday 09:30", "Tuesday 14:00"])
    }

    @Test("S3 a meeting shows its date, start time, duration and title")
    func s3() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Weekly 1:1")
        try await you.openCandra()
        you.seeMeeting(on: "Thursday", at: "09:30", lasting: "21:25", titled: "Weekly 1:1")
    }

    @Test("S4 files that aren't Hex transcripts are not listed")
    func s4() async throws {
        hex.hasMeeting(on: "Thursday", at: "09:30")
        hex.hasOtherFile(named: "notes.txt")
        hex.hasOtherFile(named: "notes.md")
        try await you.openCandra()
        await you.seeMeetings(["Thursday 09:30"])
    }

    @Test("S5 a missing Hex folder is reported with its path")
    func s5() async throws {
        hex.folderIsMissing()
        try await you.openCandra()
        you.areToldHexFolderIsMissing()
    }

    @Test("S6 a transcript Hex saves while Candra is open appears")
    func s6() async throws {
        hex.hasMeeting(on: "Tuesday", at: "14:00")
        try await you.openCandra()
        hex.savesMeeting(on: "Thursday", at: "09:30")
        await you.seeMeetings(["Thursday 09:30", "Tuesday 14:00"])
    }
}

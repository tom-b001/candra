import CandraDSL
import Testing

final class ChooseTheHexFolderSpecs {
    let (hex, you) = world()

    @Test("S1 choosing another Hex folder lists its meetings instead")
    func s1() async throws {
        let archive = otherHex()
        hex.hasMeeting(on: "Thursday", at: "09:30")
        archive.hasMeeting(on: "Tuesday", at: "14:00")
        try await you.openCandra()
        await you.seeMeetings(["Thursday 09:30"])
        await you.choosesTheHexFolder(of: archive)
        await you.seeMeetings(["Tuesday 14:00"])
    }

    @Test("S2 the chosen folder is remembered after quitting and reopening")
    func s2() async throws {
        let archive = otherHex()
        hex.hasMeeting(on: "Thursday", at: "09:30")
        archive.hasMeeting(on: "Tuesday", at: "14:00")
        try await you.openCandra()
        await you.choosesTheHexFolder(of: archive)
        try await you.quitsAndReopensCandra()
        await you.seeMeetings(["Tuesday 14:00"])
    }

    @Test("S3 using the default goes back to the usual Hex folder")
    func s3() async throws {
        let archive = otherHex()
        hex.hasMeeting(on: "Thursday", at: "09:30")
        archive.hasMeeting(on: "Tuesday", at: "14:00")
        try await you.openCandra()
        await you.choosesTheHexFolder(of: archive)
        await you.seeMeetings(["Tuesday 14:00"])
        await you.usesTheDefaultHexFolder()
        try await you.quitsAndReopensCandra()
        await you.seeMeetings(["Thursday 09:30"])
    }

    @Test("S4 a transcript saved in the chosen folder appears, one in the old folder does not")
    func s4() async throws {
        let archive = otherHex()
        hex.hasMeeting(on: "Thursday", at: "09:30")
        archive.hasMeeting(on: "Tuesday", at: "14:00")
        try await you.openCandra()
        await you.choosesTheHexFolder(of: archive)
        hex.savesMeeting(on: "Friday", at: "10:00")
        archive.savesMeeting(on: "Wednesday", at: "11:00")
        await you.seeMeetings(["Wednesday 11:00", "Tuesday 14:00"])
        archive.savesMeeting(on: "Thursday", at: "16:00")
        await you.seeMeetings(["Thursday 16:00", "Wednesday 11:00", "Tuesday 14:00"])
    }

    @Test("S5 choosing another folder closes the open meeting")
    func s5() async throws {
        let archive = otherHex()
        hex.hasMeeting(on: "Thursday", at: "09:30")
        archive.hasMeeting(on: "Tuesday", at: "14:00")
        try await you.openCandra()
        you.opensMeeting(on: "Thursday", at: "09:30")
        await you.choosesTheHexFolder(of: archive)
        you.seeNoMeetingOpen()
    }

    @Test("S6 a chosen folder that goes missing is reported, not replaced by the default")
    func s6() async throws {
        let archive = otherHex()
        hex.hasMeeting(on: "Thursday", at: "09:30")
        archive.hasMeeting(on: "Tuesday", at: "14:00")
        try await you.openCandra()
        await you.choosesTheHexFolder(of: archive)
        archive.removesTheFolder()
        try await you.quitsAndReopensCandra()
        you.areToldHexFolderIsMissing(at: archive)
        await you.seeMeetings([])
    }

    @Test("S8 a chosen folder deleted while Candra is open is reported, and the old list goes")
    func s8() async throws {
        let archive = otherHex()
        hex.hasMeeting(on: "Thursday", at: "09:30")
        archive.hasMeeting(on: "Tuesday", at: "14:00")
        try await you.openCandra()
        await you.choosesTheHexFolder(of: archive)
        await you.seeMeetings(["Tuesday 14:00"])
        archive.removesTheFolder()
        await you.areToldHexFolderGoesMissing(at: archive)
        await you.seeMeetings([])
    }

    @Test("S9 a deleted chosen folder that comes back with a meeting recovers the list")
    func s9() async throws {
        let archive = otherHex()
        hex.hasMeeting(on: "Thursday", at: "09:30")
        archive.hasMeeting(on: "Tuesday", at: "14:00")
        try await you.openCandra()
        await you.choosesTheHexFolder(of: archive)
        archive.removesTheFolder()
        await you.areToldHexFolderGoesMissing(at: archive)
        archive.savesMeeting(on: "Wednesday", at: "11:00")
        await you.seeMeetings(["Wednesday 11:00"])
        await you.areToldNothingAboutTheHexFolder()
    }

    @Test("S10 a chosen folder moved to the Trash is reported, naming its path")
    func s10() async throws {
        let archive = otherHex()
        hex.hasMeeting(on: "Thursday", at: "09:30")
        archive.hasMeeting(on: "Tuesday", at: "14:00")
        try await you.openCandra()
        await you.choosesTheHexFolder(of: archive)
        await you.seeMeetings(["Tuesday 14:00"])
        archive.movesTheFolderToTheTrash()
        await you.areToldHexFolderGoesMissing(at: archive)
        await you.seeMeetings([])
    }

    @Test("S11 a chosen folder missing at launch shows its meetings once it appears")
    func s11() async throws {
        let archive = otherHex()
        hex.hasMeeting(on: "Thursday", at: "09:30")
        try await you.openCandra()
        await you.choosesTheHexFolder(of: archive)
        try await you.quitsAndReopensCandra()
        you.areToldHexFolderIsMissing(at: archive)
        archive.savesMeeting(on: "Tuesday", at: "14:00")
        await you.seeMeetings(["Tuesday 14:00"])
        await you.areToldNothingAboutTheHexFolder()
    }
}

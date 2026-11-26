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
}

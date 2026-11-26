import CandraCore
import Foundation
import Testing

struct TimestampMentionTests {
    let meeting = Meeting(
        fileName: "m.md", title: "T", date: Date(timeIntervalSince1970: 0), duration: 4000,
        turns: [
            Turn(speaker: .you, offset: 11, text: "Morning"),
            Turn(speaker: .them, offset: 130, text: "Status."),
            Turn(speaker: .you, offset: 130, text: "Can we agree a date?"),
            Turn(speaker: .them, offset: 708, text: "Okay."),
            Turn(speaker: .you, offset: 3725, text: "Bye."),
        ])

    private func mentions(_ text: String) -> [(String, Int)] {
        Meeting.timestampMentions(in: text).map { (String(text[$0.range]), $0.seconds) }
    }

    @Test func findsMinuteAndHourTimestamps() {
        let found = mentions("At 02:10 you asked, and at 1:02:05 you closed; again (11:48).")
        #expect(found.map(\.0) == ["02:10", "1:02:05", "11:48"])
        #expect(found.map(\.1) == [130, 3725, 708])
    }

    @Test func ignoresClockTimesRatiosAndBadSeconds() {
        #expect(mentions("The 9:30 AM meeting, a 1:1, at 2:00pm, at 12:75, at 123:45, at 02:105.").isEmpty)
    }

    @Test func aTimestampShowsYourTurnAtThatTime() {
        #expect(meeting.turnIndex(at: 130) == 2)
    }

    @Test func aTimestampBetweenTurnsShowsTheTurnUnderwayThen() {
        #expect(meeting.turnIndex(at: 400) == 2)
        #expect(meeting.turnIndex(at: 5) == 0)
        #expect(meeting.turnIndex(at: 9999) == 4)
    }

    @Test func aMeetingWithNoTurnsHasNoLineToShow() {
        let empty = Meeting(fileName: "e.md", title: "E", date: Date(timeIntervalSince1970: 0), duration: 60)
        #expect(empty.turnIndex(at: 10) == nil)
    }
}

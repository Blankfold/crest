import Foundation
import Testing
@testable import SteadyCore

@Suite("Study Log session editing (M8)")
struct SessionDraftTests {
    private let calendar = Calendar.gregorian("Europe/Berlin")
    private let subject = SubjectID()

    @Test("A new session is the hour up to now, in whole minutes, entered by hand")
    func newSession() throws {
        let now = calendar.date(2026, 12, 16, 15, 42).addingTimeInterval(37)
        let draft = SessionDraft(subjectID: subject, clock: FixedClock(now: now, timeZone: calendar.timeZone))
        #expect(draft.isNew)
        #expect(draft.spans.count == 1)
        #expect(draft.spans[0].start == calendar.date(2026, 12, 16, 14, 42))
        #expect(draft.spans[0].end == calendar.date(2026, 12, 16, 15, 42))
        let session = try #require(draft.result())
        #expect(session.source == .manual && session.duration == 3600 && session.note == nil)
    }

    @Test("Problems: no time, an end before its start, overlaps, under a minute")
    func problems() {
        let start = calendar.date(2026, 12, 16, 10)
        var draft = SessionDraft(editing: StudySession(
            subjectID: subject, intervals: [DateInterval(start: start, duration: 1800)], source: .timer))
        #expect(draft.canSave)
        draft.spans[0].end = start
        #expect(draft.problems == [.endsBeforeStart(0)])
        draft.spans[0].end = start.addingTimeInterval(59)
        #expect(draft.problems == [.tooShort])
        draft.spans[0].end = start.addingTimeInterval(1800)
        draft.addSpan()
        #expect(draft.spans[1].start == start.addingTimeInterval(1800))
        #expect(draft.canSave)
        draft.spans[1].start = start.addingTimeInterval(1799)
        #expect(draft.problems == [.overlapping])
        #expect(draft.result() == nil)
        draft.removeSpan(draft.spans[1].id)
        draft.removeSpan(draft.spans[0].id)
        #expect(draft.problems == [.noTime])
    }

    @Test("The result keeps id and source, sorts the spans and trims the note")
    func result() throws {
        let start = calendar.date(2026, 12, 16, 10)
        let original = StudySession(
            subjectID: subject, intervals: [DateInterval(start: start, duration: 600)], source: .timer)
        var draft = SessionDraft(editing: original)
        #expect(!draft.isNew)
        draft.spans.insert(SessionDraft.Span(start: start.addingTimeInterval(-1200), end: start.addingTimeInterval(-600)), at: 0)
        draft.spans.swapAt(0, 1)
        draft.note = "  Chapter 4 \n"
        let session = try #require(draft.result())
        #expect(session.id == original.id && session.source == .timer)
        #expect(session.intervals.map(\.start) == [start.addingTimeInterval(-1200), start])
        #expect(session.note == "Chapter 4")
        draft.note = "   "
        #expect(try #require(draft.result()).note == nil)
    }

    @Test("Another subject drops the pin")
    func subjectDropsPin() {
        var draft = SessionDraft(editing: StudySession(
            subjectID: subject, pinnedAssessmentID: AssessmentID(),
            intervals: [DateInterval(start: Date(), duration: 600)], source: .manual))
        draft.setSubject(subject)
        #expect(draft.pinnedAssessmentID != nil)
        draft.setSubject(SubjectID())
        #expect(draft.pinnedAssessmentID == nil)
    }
}

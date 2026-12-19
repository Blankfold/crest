import Foundation
import Testing
@testable import SteadyCore

@Suite("Exam schedule and editing (M7)")
struct ExamScheduleTests {
    private let calendar = Calendar.gregorian("Europe/Berlin")
    private let profile = TestGrades16Profile()

    private func workspace() -> Workspace {
        var workspace = profile.makeWorkspace(trackingStartedAt: calendar.date(2026, 8, 1))
        workspace.subjects = [Subject(name: "A")]
        return workspace
    }

    private func exam(
        _ workspace: Workspace, _ date: Date, time: DateComponents? = nil, grade: Int? = nil,
        cancelled: Bool = false, title: String? = nil
    ) -> Assessment {
        Assessment(
            subjectID: workspace.subjects[0].id, kindKey: profile.assessmentKinds[0].key, title: title,
            date: date, time: time, grade: grade.map { .integer($0) }, isCancelled: cancelled)
    }

    private func clock(_ date: Date) -> FixedClock {
        var clock = FixedClock(now: date, timeZone: calendar.timeZone)
        clock.calendar.firstWeekday = 2
        return clock
    }

    // MARK: Term derivation

    private func dated() -> Workspace {
        var workspace = workspace()
        workspace.terms[0].start = calendar.date(2026, 8, 1, 12)
        workspace.terms[0].end = calendar.date(2027, 1, 31, 12)
        workspace.terms[1].start = calendar.date(2027, 2, 1, 12)
        workspace.terms[1].end = calendar.date(2027, 7, 31, 12)
        return workspace
    }

    @Test("A date belongs to the term whose first and last day contain it")
    func termFromDate() {
        let w = dated()
        let ids = w.terms.map(\.id)
        #expect(w.termID(containing: calendar.date(2026, 8, 1, 0, 0), calendar: calendar) == ids[0])
        #expect(w.termID(containing: calendar.date(2027, 1, 31, 23, 59), calendar: calendar) == ids[0])
        #expect(w.termID(containing: calendar.date(2027, 2, 1), calendar: calendar) == ids[1])
        #expect(w.termID(containing: calendar.date(2026, 7, 31, 23, 59), calendar: calendar) == nil)
        #expect(w.termID(containing: calendar.date(2027, 8, 1), calendar: calendar) == nil)
    }

    @Test("The day is taken in the calendar's time zone")
    func termAcrossTimeZones() {
        let w = dated()
        let lateInBerlin = calendar.date(2027, 1, 31, 23, 30)
        #expect(w.termID(containing: lateInBerlin, calendar: .gregorian("Asia/Tokyo")) == w.terms[1].id)
    }

    @Test("Overlapping terms: the earlier one; a term without dates never matches")
    func overlapAndMissingDates() {
        var w = dated()
        w.terms[1].start = calendar.date(2027, 1, 1, 12)
        #expect(w.termID(containing: calendar.date(2027, 1, 15), calendar: calendar) == w.terms[0].id)
        w.terms[0].end = nil
        #expect(w.termID(containing: calendar.date(2026, 9, 1), calendar: calendar) == nil)
    }

    @Test("An assessment's own term beats its date")
    func explicitTerm() {
        let w = dated()
        var e = exam(w, calendar.date(2026, 9, 1, 12))
        #expect(w.termID(of: e, calendar: calendar) == w.terms[0].id)
        e.termID = w.terms[1].id
        #expect(w.termID(of: e, calendar: calendar) == w.terms[1].id)
    }

    @Test("Estimates use the derived term")
    func estimateFromDate() {
        var w = dated()
        w.enrollments = [Enrollment(
            subjectID: w.subjects[0].id, termID: w.terms[0].id, levelKey: profile.courseLevels[0].key)]
        w.assessments = [exam(w, calendar.date(2026, 10, 5, 12), grade: 2)]
        let values = profile.courseValues(w, policy: .knownValuesOnly, calendar: calendar)
        let course = CourseKey(subjectID: w.subjects[0].id, termID: w.terms[0].id)
        #expect(values[course] == .estimate(GradeEstimate(Rational(2))))
    }

    // MARK: Upcoming and needs a grade

    @Test("An exam without a time lasts until the end of its day; one with a time until then")
    func dropOff() {
        var w = workspace()
        let day = calendar.date(2026, 10, 7, 12)
        w.assessments = [exam(w, day), exam(w, day, time: DateComponents(hour: 9, minute: 30))]
        let evening = clock(calendar.date(2026, 10, 7, 23, 0))
        #expect(ExamSchedule.upcoming(w, clock: evening).flatMap(\.exams) == [w.assessments[0]])
        #expect(ExamSchedule.needingGrade(w, clock: evening) == [w.assessments[1]])
        let morning = clock(calendar.date(2026, 10, 7, 9, 30))
        #expect(ExamSchedule.upcoming(w, clock: morning).flatMap(\.exams) == [w.assessments[1], w.assessments[0]])
        #expect(ExamSchedule.needingGrade(w, clock: clock(calendar.date(2026, 10, 8))).count == 2)
    }

    @Test("Upcoming: soonest first, ties in creation order, grouped by week, no cancelled ones")
    func ordering() {
        var w = workspace()
        w.assessments = [
            exam(w, calendar.date(2026, 10, 19, 12), title: "next week but one"),
            exam(w, calendar.date(2026, 10, 7, 12), title: "first"),
            exam(w, calendar.date(2026, 10, 7, 12), title: "second"),
            exam(w, calendar.date(2026, 10, 6, 12), cancelled: true),
            exam(w, calendar.date(2026, 10, 11, 12), title: "Sunday"),
        ]
        let weeks = ExamSchedule.upcoming(w, clock: clock(calendar.date(2026, 10, 5, 8)))
        #expect(weeks.map(\.start) == [calendar.date(2026, 10, 5), calendar.date(2026, 10, 19)])
        #expect(weeks[0].exams.compactMap(\.title) == ["first", "second", "Sunday"])
        #expect(weeks[1].exams.compactMap(\.title) == ["next week but one"])
    }

    @Test("Needs a grade: past, not graded, not cancelled, most recent first")
    func needingGrade() {
        var w = workspace()
        w.assessments = [
            exam(w, calendar.date(2026, 9, 1, 12), title: "old"),
            exam(w, calendar.date(2026, 9, 20, 12), title: "recent"),
            exam(w, calendar.date(2026, 9, 21, 12), grade: 2),
            exam(w, calendar.date(2026, 9, 22, 12), cancelled: true),
            exam(w, calendar.date(2026, 11, 1, 12)),
        ]
        let list = ExamSchedule.needingGrade(w, clock: clock(calendar.date(2026, 10, 1)))
        #expect(list.compactMap(\.title) == ["recent", "old"])
    }

    // MARK: Editing and undo

    @Test("Deleting puts the exam back where it was")
    func deleteAndInvert() throws {
        var w = workspace()
        w.assessments = (1...3).map { exam(w, calendar.date(2026, 10, $0, 12)) }
        let before = w
        let edit = try #require(w.editDeleting(w.assessments[1].id))
        w.apply(edit)
        #expect(w.assessments.count == 2)
        w.apply(edit.inverted)
        #expect(w == before)
    }

    @Test("Unchanged values make no edit; a removed subject's records don't come back")
    func noEdit() throws {
        var w = workspace()
        w.assessments = [exam(w, calendar.date(2026, 10, 1, 12))]
        let course = CourseKey(subjectID: w.subjects[0].id, termID: w.terms[0].id)
        #expect(w.editSaving(w.assessments[0]) == nil)
        #expect(w.editSettingResult(nil, for: course) == nil)
        let deletion = try #require(w.editDeleting(w.assessments[0].id))
        w.apply(deletion)
        w.subjects = []
        w.apply(deletion.inverted)
        #expect(w.assessments.isEmpty)
    }

    @MainActor
    private final class Box {
        var workspace: Workspace
        init(_ workspace: Workspace) { self.workspace = workspace }
    }

    @MainActor
    @Test("Undo and redo take back one edit at a time")
    func undoRedo() {
        let box = Box(workspace())
        let editor = WorkspaceEditor { box.workspace.apply($0) }
        let undo = UndoManager()
        undo.groupsByEvent = false
        func perform(_ edit: WorkspaceEdit?) {
            undo.beginUndoGrouping()
            editor.perform(edit, undoManager: undo, actionName: "Edit")
            undo.endUndoGrouping()
        }
        let empty = box.workspace
        var e = exam(box.workspace, calendar.date(2026, 10, 1, 12))
        perform(box.workspace.editSaving(e))
        let added = box.workspace
        e.grade = .integer(2)
        perform(box.workspace.editSaving(e))
        let graded = box.workspace
        let course = CourseKey(subjectID: e.subjectID, termID: box.workspace.terms[0].id)
        perform(box.workspace.editSettingResult(.integer(1), for: course))
        #expect(box.workspace.officialGrade(of: course) == .integer(1))

        undo.undo()
        #expect(box.workspace == graded)
        undo.undo()
        #expect(box.workspace == added)
        undo.undo()
        #expect(box.workspace == empty)
        undo.redo()
        undo.redo()
        #expect(box.workspace == graded)
    }

    @Test("The editor's draft: defaults, noon, empty title, weights")
    func draft() {
        let w = workspace()
        var draft = AssessmentDraft(
            subjectID: w.subjects[0].id, profile: profile, clock: clock(calendar.date(2026, 10, 1, 22)))
        #expect(draft.isNew)
        #expect(draft.assessment.date == calendar.date(2026, 10, 8, 12))
        draft.assessment.title = "  "
        draft.assessment.date = calendar.date(2026, 10, 9, 3)
        #expect(draft.result(calendar: calendar).title == nil)
        #expect(draft.result(calendar: calendar).date == calendar.date(2026, 10, 9, 12))
        #expect(draft.weightChoices.count == 7)
        draft.assessment.weight = Rational(5, 4)
        #expect(draft.weightChoices.count == 8)
    }

    // MARK: Formatting

    @Test("Estimates show one decimal, rounded half up, with the locale's separator")
    func formatting() throws {
        let german = Locale(identifier: "de_DE")
        #expect(GradeEstimate(try #require(Rational(47, 5))).formatted(locale: german) == "9,4")
        #expect(GradeEstimate(try #require(Rational(37, 4))).formatted(locale: german) == "9,3")
        #expect(GradeEstimate(try #require(Rational(189, 20))).formatted(locale: german) == "9,5")
        #expect(GradeEstimate(Rational(11)).formatted(locale: german) == "11,0")
        #expect(GradeEstimate(try #require(Rational(47, 5))).formatted(locale: Locale(identifier: "en_US")) == "9.4")
    }
}

import Foundation
import Testing
@testable import SteadyCore

@Suite("Study attribution and timer auto-assignment (M8)")
struct StudyAttributionTests {
    private let calendar = Calendar.gregorian("Europe/Berlin")
    private let profile = TestGrades16Profile()

    private func workspace() -> Workspace {
        var workspace = profile.makeWorkspace(trackingStartedAt: calendar.date(2026, 8, 1))
        workspace.subjects = [Subject(name: "Alpha"), Subject(name: "Beta")]
        return workspace
    }

    private func exam(
        _ subject: Subject, _ date: Date, time: DateComponents? = nil, grade: Int? = nil,
        target: Bool = true, cancelled: Bool = false
    ) -> Assessment {
        Assessment(
            subjectID: subject.id, kindKey: profile.assessmentKinds[0].key, date: calendar.noon(of: date),
            time: time, grade: grade.map { .integer($0) }, isStudyTarget: target, isCancelled: cancelled)
    }

    private func session(_ subject: Subject, _ start: Date, minutes: Double, pinned: AssessmentID? = nil) -> StudySession {
        StudySession(
            subjectID: subject.id, pinnedAssessmentID: pinned,
            intervals: [DateInterval(start: start, duration: minutes * 60)], source: .manual)
    }

    private func clock(_ date: Date) -> FixedClock {
        FixedClock(now: date, timeZone: calendar.timeZone)
    }

    // MARK: Attribution (§5.6)

    @Test("A session counts toward the first exam of its subject at or after its end")
    func firstExamAfter() {
        var w = workspace()
        let (alpha, beta) = (w.subjects[0], w.subjects[1])
        let first = exam(alpha, calendar.date(2026, 12, 18))
        let second = exam(alpha, calendar.date(2026, 12, 22))
        let other = exam(beta, calendar.date(2026, 12, 17))
        w.assessments = [second, other, first]
        let s1 = session(alpha, calendar.date(2026, 12, 16, 15), minutes: 60)
        let s2 = session(alpha, calendar.date(2026, 12, 19, 15), minutes: 30)
        let s3 = session(beta, calendar.date(2026, 12, 16, 15), minutes: 45)
        w.sessions = [s1, s2, s3]
        let a = StudyAttribution(w, calendar: calendar)
        #expect(a.examOfSession[s1.id] == first.id)
        #expect(a.examOfSession[s2.id] == second.id)
        #expect(a.examOfSession[s3.id] == other.id)
        #expect(a.studyTime(for: first.id) == 3600)
        #expect(a.studyTime(for: second.id) == 1800)
        #expect(a.studyTime(for: other.id) == 2700)
    }

    @Test("Exam moment: its start time, else the end of its day; 'at or after' includes equal")
    func examMoment() {
        var w = workspace()
        let alpha = w.subjects[0]
        let morning = exam(alpha, calendar.date(2026, 12, 18), time: DateComponents(hour: 8, minute: 0))
        let later = exam(alpha, calendar.date(2026, 12, 20))
        w.assessments = [morning, later]
        let before = session(alpha, calendar.date(2026, 12, 18, 7), minutes: 60)  // ends 08:00
        let after = session(alpha, calendar.date(2026, 12, 18, 7, 30), minutes: 31)  // ends 08:01
        let sameDayNoTime = session(alpha, calendar.date(2026, 12, 20, 22), minutes: 90)  // ends 23:30
        w.sessions = [before, after, sameDayNoTime]
        let a = StudyAttribution(w, calendar: calendar)
        #expect(a.examOfSession[before.id] == morning.id)
        #expect(a.examOfSession[after.id] == later.id)
        #expect(a.examOfSession[sameDayNoTime.id] == later.id)
    }

    @Test("Cancelled exams and exams that aren't study targets take nothing")
    func skipsCancelledAndNonTargets() {
        var w = workspace()
        let alpha = w.subjects[0]
        let cancelled = exam(alpha, calendar.date(2026, 12, 17), cancelled: true)
        let notTarget = exam(alpha, calendar.date(2026, 12, 18), target: false)
        let real = exam(alpha, calendar.date(2026, 12, 19))
        w.assessments = [cancelled, notTarget, real]
        let s = session(alpha, calendar.date(2026, 12, 16, 10), minutes: 60)
        w.sessions = [s]
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == real.id)
    }

    @Test("Graded exams still collect the time studied before them")
    func gradedExams() {
        var w = workspace()
        let alpha = w.subjects[0]
        let graded = exam(alpha, calendar.date(2026, 12, 17), grade: 2)
        w.assessments = [graded]
        let s = session(alpha, calendar.date(2026, 12, 16, 10), minutes: 60)
        w.sessions = [s]
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == graded.id)
    }

    @Test("Same moment: the exam created first")
    func tieCreatedFirst() {
        var w = workspace()
        let alpha = w.subjects[0]
        let a = exam(alpha, calendar.date(2026, 12, 18))
        let b = exam(alpha, calendar.date(2026, 12, 18))
        w.assessments = [a, b]
        let s = session(alpha, calendar.date(2026, 12, 16, 10), minutes: 60)
        w.sessions = [s]
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == a.id)
    }

    @Test("Sessions after the last exam wait, and attach when a later exam is added")
    func laterExamAttaches() {
        var w = workspace()
        let alpha = w.subjects[0]
        w.assessments = [exam(alpha, calendar.date(2026, 12, 10))]
        let s = session(alpha, calendar.date(2026, 12, 16, 10), minutes: 60)
        w.sessions = [s]
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == nil)
        let added = exam(alpha, calendar.date(2027, 1, 12))
        w.assessments.append(added)
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == added.id)
    }

    @Test("Moving an exam re-attributes its sessions; deleting one passes them on")
    func moveAndDelete() {
        var w = workspace()
        let alpha = w.subjects[0]
        let first = exam(alpha, calendar.date(2026, 12, 18))
        let second = exam(alpha, calendar.date(2026, 12, 22))
        w.assessments = [first, second]
        let s = session(alpha, calendar.date(2026, 12, 17, 10), minutes: 60)
        w.sessions = [s]
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == first.id)

        // Moved before the session: the session now belongs to the next exam.
        w.assessments[0].date = calendar.noon(of: calendar.date(2026, 12, 16))
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == second.id)
        // Moved back.
        w.assessments[0].date = calendar.noon(of: calendar.date(2026, 12, 19))
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == first.id)
        // Deleted.
        w.apply(w.editDeleting(first.id)!)
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == second.id)
        // Cancelled.
        w.assessments[0].isCancelled = true
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == nil)
    }

    @Test("A pin wins; a pin to a deleted exam falls back to the automatic exam")
    func pins() {
        var w = workspace()
        let alpha = w.subjects[0]
        let first = exam(alpha, calendar.date(2026, 12, 18))
        let second = exam(alpha, calendar.date(2026, 12, 22))
        w.assessments = [first, second]
        let s = session(alpha, calendar.date(2026, 12, 17, 10), minutes: 60, pinned: second.id)
        w.sessions = [s]
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == second.id)
        w.assessments.removeAll { $0.id == second.id }
        #expect(StudyAttribution(w, calendar: calendar).examOfSession[s.id] == first.id)
    }

    @Test("The running timer's time counts as an extra session")
    func extraSessions() {
        var w = workspace()
        let alpha = w.subjects[0]
        let e = exam(alpha, calendar.date(2026, 12, 18))
        w.assessments = [e]
        let now = calendar.date(2026, 12, 16, 15)
        let running = RunningTimer.started(subjectID: alpha.id, at: calendar.date(2026, 12, 16, 14, 18))
        let a = StudyAttribution(w, calendar: calendar, extraSessions: [running.provisionalSession(at: now)])
        #expect(a.studyTime(for: e.id) == 42 * 60)
    }

    @Test("sessions(countingToward:) lists an exam's sessions in time order")
    func sessionsForExam() {
        var w = workspace()
        let alpha = w.subjects[0]
        let e = exam(alpha, calendar.date(2026, 12, 18))
        w.assessments = [e]
        let late = session(alpha, calendar.date(2026, 12, 17, 10), minutes: 30)
        let early = session(alpha, calendar.date(2026, 12, 16, 10), minutes: 30)
        w.sessions = [late, early]
        #expect(w.sessions(countingToward: e.id, calendar: calendar).map(\.id) == [early.id, late.id])
    }

    // MARK: Totals

    @Test("Today's total counts only the part of each session on that day")
    func todayTotal() {
        var w = workspace()
        let alpha = w.subjects[0]
        w.sessions = [
            session(alpha, calendar.date(2026, 12, 15, 23, 30), minutes: 60),  // 30 min today
            session(alpha, calendar.date(2026, 12, 16, 10), minutes: 45),
            session(alpha, calendar.date(2026, 12, 16, 23, 45), minutes: 30),  // 15 min today
            session(alpha, calendar.date(2026, 12, 17, 9), minutes: 60),
        ]
        let running = RunningTimer.started(subjectID: alpha.id, at: calendar.date(2026, 12, 16, 20))
        let today = calendar.date(2026, 12, 16, 21)
        #expect(w.studyTime(onDayOf: today, calendar: calendar) == 90 * 60)
        #expect(w.studyTime(onDayOf: today, calendar: calendar, extraSessions: [running.provisionalSession(at: today)])
            == 150 * 60)
    }

    @Test("Half-year totals go by the day a session starts")
    func termTotals() {
        var w = workspace()
        let alpha = w.subjects[0]
        w.terms[0].start = calendar.date(2026, 8, 1, 12)
        w.terms[0].end = calendar.date(2027, 1, 31, 12)
        w.terms[1].start = calendar.date(2027, 2, 1, 12)
        w.terms[1].end = calendar.date(2027, 7, 31, 12)
        w.sessions = [
            session(alpha, calendar.date(2026, 12, 16, 10), minutes: 60),
            session(alpha, calendar.date(2027, 1, 31, 23, 30), minutes: 60),  // starts in Hj 1
            session(alpha, calendar.date(2027, 2, 2, 10), minutes: 20),
            session(alpha, calendar.date(2027, 9, 1, 10), minutes: 20),  // outside every half-year
            session(w.subjects[1], calendar.date(2026, 12, 16, 10), minutes: 99),
        ]
        let totals = w.studyTimeByTerm(of: alpha.id, calendar: calendar)
        #expect(totals == [w.terms[0].id: 120 * 60, w.terms[1].id: 20 * 60])
    }

    // MARK: Auto-assignment (§5.7)

    @Test("The timer starts with the subject of the next ungraded study-target exam")
    func nextExamSubject() {
        var w = workspace()
        let (alpha, beta) = (w.subjects[0], w.subjects[1])
        w.assessments = [
            exam(alpha, calendar.date(2026, 12, 20)),
            exam(beta, calendar.date(2026, 12, 17), grade: 2),  // graded early: skipped
            exam(beta, calendar.date(2026, 12, 17), target: false),
            exam(beta, calendar.date(2026, 12, 17), cancelled: true),
            exam(beta, calendar.date(2026, 12, 10)),  // past
        ]
        #expect(TimerAssignment.suggestedSubject(w, clock: clock(calendar.date(2026, 12, 16, 9))) == alpha.id)
        w.assessments.append(exam(beta, calendar.date(2026, 12, 19)))
        #expect(TimerAssignment.suggestedSubject(w, clock: clock(calendar.date(2026, 12, 16, 9))) == beta.id)
    }

    @Test("Same moment: the exam created first decides")
    func assignmentTie() {
        var w = workspace()
        let (alpha, beta) = (w.subjects[0], w.subjects[1])
        w.assessments = [exam(beta, calendar.date(2026, 12, 18)), exam(alpha, calendar.date(2026, 12, 18))]
        #expect(TimerAssignment.suggestedSubject(w, clock: clock(calendar.date(2026, 12, 16))) == beta.id)
        w.assessments.reverse()
        #expect(TimerAssignment.suggestedSubject(w, clock: clock(calendar.date(2026, 12, 16))) == alpha.id)
    }

    @Test("An exam is upcoming until its time; without a time until the end of its day")
    func assignmentDropOff() {
        var w = workspace()
        let (alpha, beta) = (w.subjects[0], w.subjects[1])
        w.assessments = [
            exam(alpha, calendar.date(2026, 12, 16), time: DateComponents(hour: 10, minute: 0)),
            exam(beta, calendar.date(2026, 12, 16)),
        ]
        #expect(TimerAssignment.suggestedSubject(w, clock: clock(calendar.date(2026, 12, 16, 9, 59))) == alpha.id)
        #expect(TimerAssignment.suggestedSubject(w, clock: clock(calendar.date(2026, 12, 16, 10, 1))) == beta.id)
    }

    @Test("No upcoming exam: the subject studied last; nothing at all: none")
    func fallbacks() {
        var w = workspace()
        let (alpha, beta) = (w.subjects[0], w.subjects[1])
        let now = clock(calendar.date(2026, 12, 16, 9))
        #expect(TimerAssignment.suggestedSubject(w, clock: now) == nil)
        w.sessions = [
            session(beta, calendar.date(2026, 12, 14, 10), minutes: 30),
            session(alpha, calendar.date(2026, 12, 13, 10), minutes: 30),
        ]
        #expect(TimerAssignment.suggestedSubject(w, clock: now) == beta.id)
        w.subjects[1].isArchived = true
        #expect(TimerAssignment.suggestedSubject(w, clock: now) == alpha.id)
    }

    // MARK: Undoable session edits

    @Test("Adding, changing and deleting a session can be undone")
    func sessionEdits() throws {
        var w = workspace()
        let alpha = w.subjects[0]
        let s = session(alpha, calendar.date(2026, 12, 16, 10), minutes: 30)
        let other = session(alpha, calendar.date(2026, 12, 15, 10), minutes: 30)
        w.sessions = [other]
        let add = try #require(w.editSaving(s))
        w.apply(add)
        #expect(w.sessions.map(\.id) == [other.id, s.id])
        var changed = s
        changed.note = "Chapter 4"
        #expect(w.editSaving(s) == nil)
        let change = try #require(w.editSaving(changed))
        w.apply(change)
        #expect(w.sessions[1].note == "Chapter 4")
        w.apply(change.inverted)
        #expect(w.sessions[1].note == nil)
        let delete = try #require(w.editDeletingSession(other.id))
        w.apply(delete)
        #expect(w.sessions.map(\.id) == [s.id])
        w.apply(delete.inverted)
        #expect(w.sessions.map(\.id) == [other.id, s.id])
        w.apply(add.inverted)
        #expect(w.sessions.map(\.id) == [other.id])
    }
}

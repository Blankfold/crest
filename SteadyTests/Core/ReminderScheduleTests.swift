import Foundation
import Testing
@testable import SteadyCore

@Suite("Reminder schedule (M10)")
struct ReminderScheduleTests {
    private let berlin = Calendar.gregorian("Europe/Berlin")
    private let profile = TestGrades16Profile()
    private let evening = 19 * 60

    private func workspace(_ exams: [Assessment]) -> Workspace {
        var workspace = profile.makeWorkspace(trackingStartedAt: berlin.date(2026, 8, 1))
        workspace.subjects = [Subject(name: "Alpha")]
        workspace.assessments = exams
        return workspace
    }

    private func exam(
        _ calendar: Calendar, _ date: Date, time: DateComponents? = nil, grade: Int? = nil,
        target: Bool = true, cancelled: Bool = false, subject: Subject? = nil
    ) -> Assessment {
        Assessment(
            subjectID: subject?.id ?? SubjectID(), kindKey: "exam", date: calendar.noon(of: date), time: time,
            grade: grade.map { .integer($0) }, isStudyTarget: target, isCancelled: cancelled)
    }

    private func clock(_ date: Date, _ calendar: Calendar) -> FixedClock {
        FixedClock(now: date, timeZone: calendar.timeZone)
    }

    @Test("The evening before at the set time, as an instant and as wall-clock components")
    func basic() throws {
        let e = exam(berlin, berlin.date(2026, 12, 22))
        let items = ReminderSchedule.items(workspace([e]), minutes: evening, clock: clock(berlin.date(2026, 12, 17, 10), berlin))
        let item = try #require(items.first)
        #expect(items.count == 1)
        #expect(item.id == e.id)
        #expect(item.fireDate == berlin.date(2026, 12, 21, 19))
        #expect(item.fireComponents.year == 2026 && item.fireComponents.month == 12 && item.fireComponents.day == 21)
        #expect(item.fireComponents.hour == 19 && item.fireComponents.minute == 0)
        #expect(item.fireComponents.timeZone == nil)
    }

    @Test("An exam time doesn't change the reminder; month and year boundaries work")
    func timeOfDay() throws {
        let e = exam(berlin, berlin.date(2027, 1, 1), time: DateComponents(hour: 8, minute: 15))
        let item = try #require(
            ReminderSchedule.items(workspace([e]), minutes: 20 * 60 + 30, clock: clock(berlin.date(2026, 12, 17), berlin)).first)
        #expect(item.fireDate == berlin.date(2026, 12, 31, 20, 30))
        #expect(item.fireComponents.year == 2026 && item.fireComponents.day == 31)
    }

    @Test("Graded, cancelled and non-target exams get none")
    func skipped() {
        let w = workspace([
            exam(berlin, berlin.date(2026, 12, 22), grade: 2),
            exam(berlin, berlin.date(2026, 12, 23), cancelled: true),
            exam(berlin, berlin.date(2026, 12, 24), target: false),
        ])
        #expect(ReminderSchedule.items(w, minutes: evening, clock: clock(berlin.date(2026, 12, 17), berlin)).isEmpty)
    }

    @Test("An evening that has passed gets none; exactly now gets none; a minute ahead does")
    func passed() {
        let e = exam(berlin, berlin.date(2026, 12, 22))
        let w = workspace([e])
        // The evening before is 21 Dec 19:00.
        #expect(ReminderSchedule.items(w, minutes: evening, clock: clock(berlin.date(2026, 12, 21, 20), berlin)).isEmpty)
        #expect(ReminderSchedule.items(w, minutes: evening, clock: clock(berlin.date(2026, 12, 21, 19), berlin)).isEmpty)
        #expect(ReminderSchedule.items(w, minutes: evening, clock: clock(berlin.date(2026, 12, 21, 18, 59), berlin)).count == 1)
        // Today's exam (its evening was yesterday).
        #expect(ReminderSchedule.items(w, minutes: evening, clock: clock(berlin.date(2026, 12, 22, 7), berlin)).isEmpty)
    }

    @Test("Daylight saving: the reminder stays at 19:00 local on the day the clocks change")
    func daylightSaving() throws {
        // Autumn: clocks go back on Sun 25 Oct 2026; 19:00 that day is CET (UTC+1), the day before CEST (UTC+2).
        let autumn = exam(berlin, berlin.date(2026, 10, 26))
        let saturday = exam(berlin, berlin.date(2026, 10, 25))
        let items = ReminderSchedule.items(
            workspace([autumn, saturday]), minutes: evening, clock: clock(berlin.date(2026, 10, 1), berlin))
        #expect(items.count == 2)
        let utc = Calendar.gregorian("UTC")
        #expect(utc.dateComponents([.day, .hour], from: items[0].fireDate).hour == 17)  // Sat 24 Oct, 19:00 CEST
        #expect(utc.dateComponents([.day, .hour], from: items[1].fireDate).hour == 18)  // Sun 25 Oct, 19:00 CET
        #expect(items[1].fireComponents.hour == 19)
        // Spring: clocks go forward on Sun 28 Mar 2027.
        let spring = exam(berlin, berlin.date(2027, 3, 29))
        let item = try #require(
            ReminderSchedule.items(workspace([spring]), minutes: evening, clock: clock(berlin.date(2027, 3, 1), berlin)).first)
        #expect(item.fireDate == berlin.date(2027, 3, 28, 19))
        #expect(utc.component(.hour, from: item.fireDate) == 17)
    }

    @Test("A reminder time that doesn't exist that day moves to the next valid time")
    func nonexistentTime() throws {
        // 02:30 on 28 Mar 2027 in Berlin does not exist (02:00 → 03:00).
        let spring = exam(berlin, berlin.date(2027, 3, 29))
        let item = try #require(
            ReminderSchedule.items(workspace([spring]), minutes: 2 * 60 + 30, clock: clock(berlin.date(2027, 3, 1), berlin)).first)
        #expect(item.fireComponents.day == 28)
        #expect(item.fireComponents.hour == 3)
        #expect(item.fireDate > berlin.date(2027, 3, 28, 1))
    }

    @Test("Another time zone: the evening before is local to the clock")
    func otherZone() throws {
        let newYork = Calendar.gregorian("America/New_York")
        let e = exam(newYork, newYork.date(2026, 12, 22))
        let item = try #require(
            ReminderSchedule.items(workspace([e]), minutes: evening, clock: clock(newYork.date(2026, 12, 17), newYork)).first)
        #expect(item.fireDate == newYork.date(2026, 12, 21, 19))
        #expect(Calendar.gregorian("UTC").component(.hour, from: item.fireDate) == 0)  // 19:00 EST = 00:00 UTC
    }

    @Test("Soonest first, ties in creation order, at most 60; the time is clamped to the day")
    func order() throws {
        let subject = Subject(name: "Alpha")
        var exams: [Assessment] = []
        for day in 0..<65 {
            exams.append(exam(berlin, berlin.date(byAdding: .day, value: 70 - day, to: berlin.date(2026, 12, 17))!, subject: subject))
        }
        let same1 = exam(berlin, berlin.date(2026, 12, 20), subject: subject)
        let same2 = exam(berlin, berlin.date(2026, 12, 20), subject: subject)
        exams += [same2, same1]
        // Creation order = array order: same2 was created first.
        let items = ReminderSchedule.items(workspace(exams), minutes: evening, clock: clock(berlin.date(2026, 12, 17), berlin))
        #expect(items.count == ReminderSchedule.maxPending)
        #expect(items.map(\.fireDate) == items.map(\.fireDate).sorted())
        #expect(items[0].id == same2.id && items[1].id == same1.id)
        #expect(ReminderSchedule.clamped(minutes: -5) == 0)
        #expect(ReminderSchedule.clamped(minutes: 5000) == 1439)
    }

    @Test("Moving, deleting and grading an exam changes the plan on the next computation")
    func rescheduling() {
        var w = workspace([exam(berlin, berlin.date(2026, 12, 22))])
        let now = clock(berlin.date(2026, 12, 17), berlin)
        let id = w.assessments[0].id
        #expect(ReminderSchedule.items(w, minutes: evening, clock: now).map(\.fireDate) == [berlin.date(2026, 12, 21, 19)])
        w.assessments[0].date = berlin.noon(of: berlin.date(2026, 12, 29))
        #expect(ReminderSchedule.items(w, minutes: evening, clock: now).map(\.fireDate) == [berlin.date(2026, 12, 28, 19)])
        w.assessments[0].grade = .integer(2)
        #expect(ReminderSchedule.items(w, minutes: evening, clock: now).isEmpty)
        w.assessments[0].grade = nil
        w.assessments.removeAll { $0.id == id }
        #expect(ReminderSchedule.items(w, minutes: evening, clock: now).isEmpty)
    }
}

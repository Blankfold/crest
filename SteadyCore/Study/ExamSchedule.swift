import Foundation

// Where exams sit in time (PLAN §5.2, §5.6, §7.3). Derived, never stored.

extension Workspace {
    /// The term whose start and end days contain `date`. A term needs both dates. If terms
    /// overlap, the earlier one (by `index`) wins; `nil` if no term contains the day.
    public func termID(containing date: Date, calendar: Calendar) -> TermID? {
        let day = calendar.startOfDay(for: date)
        return terms.sorted { $0.index < $1.index }.first { term in
            guard let start = term.start, let end = term.end else { return false }
            return calendar.startOfDay(for: start) <= day && day <= calendar.startOfDay(for: end)
        }?.id
    }

    /// The assessment's own term, else the one its date falls in (§5.2).
    public func termID(of assessment: Assessment, calendar: Calendar) -> TermID? {
        assessment.termID ?? termID(containing: assessment.date, calendar: calendar)
    }
}

extension Assessment {
    /// When the exam is over for the app (§5.6): its date at its start time, or the last
    /// second of the day if it has no time.
    public func examMoment(calendar: Calendar) -> Date {
        if let hour = time?.hour,
            let moment = calendar.date(bySettingHour: hour, minute: time?.minute ?? 0, second: 0, of: date) {
            return moment
        }
        let start = calendar.startOfDay(for: date)
        let next = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return next.addingTimeInterval(-1)
    }
}

/// The exams of one calendar week.
public struct ExamWeek: Sendable, Equatable, Identifiable {
    /// The first moment of the week (the calendar decides which day weeks start on).
    public var start: Date
    public var exams: [Assessment]

    public var id: Date { start }
}

/// The two lists of the Upcoming page (§7.3). Cancelled exams are in neither.
public enum ExamSchedule {
    /// Exams whose moment is now or later, soonest first, grouped by week. Exams at the same
    /// moment keep the order they were created in.
    public static func upcoming(_ workspace: Workspace, clock: some Clock) -> [ExamWeek] {
        let calendar = clock.calendar
        let now = clock.now
        var weeks: [ExamWeek] = []
        for (moment, exam) in dated(workspace, calendar: calendar) where moment >= now {
            let start = calendar.dateInterval(of: .weekOfYear, for: moment)?.start
                ?? calendar.startOfDay(for: moment)
            if weeks.last?.start == start {
                weeks[weeks.count - 1].exams.append(exam)
            } else {
                weeks.append(ExamWeek(start: start, exams: [exam]))
            }
        }
        return weeks
    }

    /// Past exams without a grade, most recent first.
    public static func needingGrade(_ workspace: Workspace, clock: some Clock) -> [Assessment] {
        let now = clock.now
        return dated(workspace, calendar: clock.calendar)
            .filter { $0.moment < now && $0.exam.grade == nil }
            .reversed()
            .map(\.exam)
    }

    private static func dated(
        _ workspace: Workspace, calendar: Calendar
    ) -> [(moment: Date, exam: Assessment)] {
        workspace.assessments.enumerated()
            .filter { !$0.element.isCancelled }
            .map { (moment: $0.element.examMoment(calendar: calendar), offset: $0.offset, exam: $0.element) }
            .sorted { ($0.moment, $0.offset) < ($1.moment, $1.offset) }
            .map { (moment: $0.moment, exam: $0.exam) }
    }
}

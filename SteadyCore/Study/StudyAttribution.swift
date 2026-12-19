import Foundation

// Which exam a study session counts toward (PLAN §5.6) and the totals built on it. Derived,
// never stored: moving or deleting an exam re-attributes on the next computation.

extension StudySession {
    /// The end of the last interval; `nil` for a session without intervals.
    public var end: Date? { intervals.map(\.end).max() }

    /// The start of the first interval; `nil` for a session without intervals.
    public var start: Date? { intervals.map(\.start).min() }
}

/// Every session's exam, computed once for a workspace.
public struct StudyAttribution: Sendable {
    /// Session → the exam it counts toward. Sessions counting toward none are absent.
    public let examOfSession: [SessionID: AssessmentID]
    /// Exam → total study time attributed to it.
    public let timeOfExam: [AssessmentID: TimeInterval]

    /// - `extraSessions`: sessions not in the workspace, e.g. the running timer's time so far.
    public init(_ workspace: Workspace, calendar: Calendar, extraSessions: [StudySession] = []) {
        let byID = Dictionary(workspace.assessments.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // Per subject: the exams a session may fall to, by moment, ties in creation order.
        var targets: [SubjectID: [(moment: Date, id: AssessmentID)]] = [:]
        for exam in workspace.assessments where exam.isStudyTarget && !exam.isCancelled {
            targets[exam.subjectID, default: []].append((exam.examMoment(calendar: calendar), exam.id))
        }
        for key in targets.keys {
            // A stable sort keeps creation order for equal moments.
            targets[key] = targets[key]?.enumerated()
                .sorted { ($0.element.moment, $0.offset) < ($1.element.moment, $1.offset) }
                .map(\.element)
        }

        var examOfSession: [SessionID: AssessmentID] = [:]
        var timeOfExam: [AssessmentID: TimeInterval] = [:]
        for session in workspace.sessions + extraSessions {
            let exam: AssessmentID?
            if let pinned = session.pinnedAssessmentID, byID[pinned] != nil {
                exam = pinned
            } else if let end = session.end {
                exam = targets[session.subjectID]?.first { $0.moment >= end }?.id
            } else {
                exam = nil
            }
            guard let exam else { continue }
            examOfSession[session.id] = exam
            timeOfExam[exam, default: 0] += session.duration
        }
        self.examOfSession = examOfSession
        self.timeOfExam = timeOfExam
    }

    /// Study time before an exam (§5.6); 0 if none.
    public func studyTime(for exam: AssessmentID) -> TimeInterval {
        timeOfExam[exam] ?? 0
    }
}

extension Workspace {
    /// The sessions that count toward `exam`, earliest first.
    public func sessions(countingToward exam: AssessmentID, calendar: Calendar) -> [StudySession] {
        let attribution = StudyAttribution(self, calendar: calendar)
        return sessions
            .filter { attribution.examOfSession[$0.id] == exam }
            .sorted { ($0.start ?? .distantPast) < ($1.start ?? .distantPast) }
    }

    /// Study time on the calendar day containing `day`, over all subjects. Sessions crossing
    /// midnight count only their part on that day.
    public func studyTime(onDayOf day: Date, calendar: Calendar, extraSessions: [StudySession] = []) -> TimeInterval {
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return 0 }
        let dayInterval = DateInterval(start: start, end: end)
        return (sessions + extraSessions).flatMap(\.intervals).reduce(0) { total, interval in
            total + (interval.intersection(with: dayInterval)?.duration ?? 0)
        }
    }

    /// A subject's study time per half-year, by the day each session starts (owner decision,
    /// M8). Sessions on days outside every half-year count toward none.
    public func studyTimeByTerm(of subject: SubjectID, calendar: Calendar) -> [TermID: TimeInterval] {
        var totals: [TermID: TimeInterval] = [:]
        for session in sessions where session.subjectID == subject {
            guard let start = session.start, let term = termID(containing: start, calendar: calendar) else { continue }
            totals[term, default: 0] += session.duration
        }
        return totals
    }
}

/// Which subject a new timer starts with (PLAN §5.7).
public enum TimerAssignment {
    /// The subject of the next upcoming exam (earliest moment at or after now, a study target,
    /// not cancelled, no grade yet; same moment: created first). None: the subject studied
    /// last. None at all: `nil`, and the user picks. Archived subjects are skipped.
    public static func suggestedSubject(_ workspace: Workspace, clock: some Clock) -> SubjectID? {
        let active = Set(workspace.subjects.filter { !$0.isArchived }.map(\.id))
        let now = clock.now
        let next = workspace.assessments.enumerated()
            .filter { item in
                let exam = item.element
                return exam.isStudyTarget && !exam.isCancelled && exam.grade == nil && active.contains(exam.subjectID)
            }
            .map { (moment: $0.element.examMoment(calendar: clock.calendar), offset: $0.offset, exam: $0.element) }
            .filter { $0.moment >= now }
            .min { ($0.moment, $0.offset) < ($1.moment, $1.offset) }
        if let next { return next.exam.subjectID }
        return lastStudiedSubject(workspace, among: active)
    }

    /// The subject of the session that ended last.
    static func lastStudiedSubject(_ workspace: Workspace, among active: Set<SubjectID>) -> SubjectID? {
        workspace.sessions
            .filter { active.contains($0.subjectID) && $0.end != nil }
            .max { ($0.end ?? .distantPast) < ($1.end ?? .distantPast) }?
            .subjectID
    }
}

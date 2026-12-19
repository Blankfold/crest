import Foundation

// Which graded exams Insights may use, and the numbers it plots (PLAN §8). Derived, never
// stored, and generic: results come through the profile's `GradeScale`.

/// The fixed numbers of Insights (PLAN §8). Product rules, not grading rules.
public enum InsightsRules {
    /// Below this many eligible exams only "not enough data yet" is shown (D-07).
    public static let minimumExams = 8
    /// Exams in the first days of tracking are not eligible: their study time is partial.
    public static let warmUpDays = 14
    /// |ρ| from here on: "a weak tendency".
    public static let weakLink = Rational(1, 5)!
    /// |ρ| from here on: "a clear tendency".
    public static let clearLink = Rational(2, 5)!
}

/// One eligible exam: study time before it against its result.
public struct InsightsPoint: Sendable, Equatable, Identifiable {
    public var id: AssessmentID
    public var subjectID: SubjectID
    /// The exam's day.
    public var date: Date
    /// Study time counted toward the exam (§5.6).
    public var studyTime: TimeInterval
    public var grade: GradeValue
    /// The result on its scale from 0 (worst) to 1 (best), whichever way the scale runs.
    public var result: Double

    public var studyHours: Double { studyTime / 3600 }

    public init(
        id: AssessmentID, subjectID: SubjectID, date: Date, studyTime: TimeInterval,
        grade: GradeValue, result: Double
    ) {
        self.id = id
        self.subjectID = subjectID
        self.date = date
        self.studyTime = studyTime
        self.grade = grade
        self.result = result
    }
}

public enum InsightsEligibility {
    /// The eligible exams, by exam moment (ties in creation order).
    ///
    /// An exam is eligible when it has a grade on `scale`, is a study target, isn't excluded
    /// from Insights and isn't cancelled, and
    /// - its attribution window started at or after `trackingStartedAt`: the window starts at
    ///   the moment of the previous exam of the same subject (any non-cancelled study target,
    ///   graded or not, as in §5.6), or at `trackingStartedAt` for the subject's first exam;
    /// - its day is at least `InsightsRules.warmUpDays` calendar days after `trackingStartedAt`.
    public static func points(
        _ workspace: Workspace, scale: GradeScale, calendar: Calendar
    ) -> [InsightsPoint] {
        let attribution = StudyAttribution(workspace, calendar: calendar)
        let ordered = workspace.assessments.enumerated()
            .filter { $0.element.isStudyTarget && !$0.element.isCancelled }
            .map { (moment: $0.element.examMoment(calendar: calendar), offset: $0.offset, exam: $0.element) }
            .sorted { ($0.moment, $0.offset) < ($1.moment, $1.offset) }

        var previousMoment: [SubjectID: Date] = [:]
        var points: [InsightsPoint] = []
        for item in ordered {
            let exam = item.exam
            let windowStart = previousMoment[exam.subjectID] ?? workspace.trackingStartedAt
            previousMoment[exam.subjectID] = item.moment
            guard !exam.excludedFromInsights, let grade = exam.grade,
                let result = scale.normalized(grade),
                windowStart >= workspace.trackingStartedAt,
                calendar.calendarDays(from: workspace.trackingStartedAt, to: exam.date) >= InsightsRules.warmUpDays
            else { continue }
            points.append(
                InsightsPoint(
                    id: exam.id, subjectID: exam.subjectID, date: exam.date,
                    studyTime: attribution.studyTime(for: exam.id), grade: grade, result: result))
        }
        return points
    }
}

import Foundation

/// An exam or other graded work (PLAN §5.2).
public struct Assessment: Codable, Sendable, Hashable, Identifiable {
    public var id: AssessmentID
    public var subjectID: SubjectID
    /// Derived from `date` when nil.
    public var termID: TermID?
    /// Profile-defined kind key, e.g. "exam" or "test".
    public var kindKey: String
    public var title: String?
    /// The day of the assessment.
    public var date: Date
    /// Optional start time (hour and minute) on that day.
    public var time: DateComponents?
    /// `nil` = the kind's default weight.
    public var weight: Rational?
    /// `nil` until entered.
    public var grade: GradeValue?
    /// Whether the timer may auto-assign to it (default comes from the kind).
    public var isStudyTarget: Bool
    /// "I studied for this outside Steady."
    public var excludedFromInsights: Bool
    public var isCancelled: Bool

    public init(
        id: AssessmentID = AssessmentID(), subjectID: SubjectID, termID: TermID? = nil,
        kindKey: String, title: String? = nil, date: Date, time: DateComponents? = nil,
        weight: Rational? = nil, grade: GradeValue? = nil, isStudyTarget: Bool = true,
        excludedFromInsights: Bool = false, isCancelled: Bool = false
    ) {
        self.id = id
        self.subjectID = subjectID
        self.termID = termID
        self.kindKey = kindKey
        self.title = title
        self.date = date
        self.time = time
        self.weight = weight
        self.grade = grade
        self.isStudyTarget = isStudyTarget
        self.excludedFromInsights = excludedFromInsights
        self.isCancelled = isCancelled
    }
}

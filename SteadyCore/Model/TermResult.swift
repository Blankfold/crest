import Foundation

/// The official grade of a subject for a term (from the school report), PLAN §5.2.
public struct TermResult: Codable, Sendable, Hashable {
    public var subjectID: SubjectID
    public var termID: TermID
    public var grade: GradeValue

    public init(subjectID: SubjectID, termID: TermID, grade: GradeValue) {
        self.subjectID = subjectID
        self.termID = termID
        self.grade = grade
    }
}

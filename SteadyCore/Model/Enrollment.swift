import Foundation

/// One subject taken in one term at one level: a "course" (PLAN §5.2).
public struct Enrollment: Codable, Sendable, Hashable {
    public var subjectID: SubjectID
    public var termID: TermID
    /// Profile-defined level key, e.g. "advanced" or "basic".
    public var levelKey: String

    public init(subjectID: SubjectID, termID: TermID, levelKey: String) {
        self.subjectID = subjectID
        self.termID = termID
        self.levelKey = levelKey
    }
}

import Foundation

/// A block of study time (PLAN §5.2). Pauses are gaps between the intervals.
/// Which exam it counts towards is derived (§5.6), not stored, unless the user pinned one.
public struct StudySession: Codable, Sendable, Hashable, Identifiable {
    public enum Source: String, Codable, Sendable, Hashable {
        case timer
        case manual
    }

    public var id: SessionID
    public var subjectID: SubjectID
    /// Only set when the user pinned the session to an exam explicitly.
    public var pinnedAssessmentID: AssessmentID?
    public var intervals: [DateInterval]
    public var source: Source
    public var note: String?

    public init(
        id: SessionID = SessionID(), subjectID: SubjectID, pinnedAssessmentID: AssessmentID? = nil,
        intervals: [DateInterval], source: Source, note: String? = nil
    ) {
        self.id = id
        self.subjectID = subjectID
        self.pinnedAssessmentID = pinnedAssessmentID
        self.intervals = intervals
        self.source = source
        self.note = note
    }

    /// Total studied time: the sum of the intervals (pauses excluded).
    public var duration: TimeInterval {
        intervals.reduce(0) { $0 + $1.duration }
    }
}

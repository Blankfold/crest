import Foundation

/// The timer that is running or paused, stored on its own in `timer.json` so it survives
/// quit and crash (PLAN §5.2, D-23). The behavior (state machine) arrives in M8.
public struct RunningTimer: Codable, Sendable, Hashable {
    public var subjectID: SubjectID
    public var pinnedAssessmentID: AssessmentID?
    /// Closed intervals so far.
    public var intervals: [DateInterval]
    /// `nil` = paused.
    public var runningSince: Date?
    /// Written about once a minute while running.
    public var lastHeartbeat: Date

    public init(
        subjectID: SubjectID, pinnedAssessmentID: AssessmentID? = nil,
        intervals: [DateInterval] = [], runningSince: Date?, lastHeartbeat: Date
    ) {
        self.subjectID = subjectID
        self.pinnedAssessmentID = pinnedAssessmentID
        self.intervals = intervals
        self.runningSince = runningSince
        self.lastHeartbeat = lastHeartbeat
    }
}

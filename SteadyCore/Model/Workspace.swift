import Foundation

/// All user data in one value (PLAN §5.2), stored as `steady.json`. Facts only: nothing
/// derived is stored (§5.1).
public struct Workspace: Codable, Sendable, Hashable {
    /// The schema version this build writes. Migrations arrive with the store (M2).
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var profile: ProfileSelection
    public var subjects: [Subject]
    public var terms: [Term]
    public var enrollments: [Enrollment]
    public var assessments: [Assessment]
    public var termResults: [TermResult]
    public var sessions: [StudySession]
    /// First launch; used by Insights eligibility (PLAN §8).
    public var trackingStartedAt: Date

    public init(
        schemaVersion: Int = Workspace.currentSchemaVersion,
        profile: ProfileSelection,
        subjects: [Subject] = [],
        terms: [Term] = [],
        enrollments: [Enrollment] = [],
        assessments: [Assessment] = [],
        termResults: [TermResult] = [],
        sessions: [StudySession] = [],
        trackingStartedAt: Date
    ) {
        self.schemaVersion = schemaVersion
        self.profile = profile
        self.subjects = subjects
        self.terms = terms
        self.enrollments = enrollments
        self.assessments = assessments
        self.termResults = termResults
        self.sessions = sessions
        self.trackingStartedAt = trackingStartedAt
    }
}

import Foundation

/// The Abitur BW profile's private state, stored in `ProfileSelection.state` (PLAN §5.5).
/// Facts and user choices only; everything computed from them is derived (§5.1).
public struct AbiturBWState: Codable, Sendable, Hashable {
    public static let currentStateVersion = 1

    public var stateVersion: Int
    /// The Abitur year. Only `AbiturBWRules.supportedCohorts` are enabled (V-12).
    public var cohort: Int
    /// The two oral exam subjects; 0–2 entries while undecided (R-13).
    public var oralSubjects: [SubjectID]
    public var besondereLernleistung: BesondereLernleistung?
    /// Points the user assumes for future courses (D-04 override).
    public var projectionOverrides: [CourseKey: Int]
    /// Points the user assumes for Abitur exam parts (D-04).
    public var examAssumptions: [SubjectID: ExamAssumption]

    public init(
        stateVersion: Int = AbiturBWState.currentStateVersion,
        cohort: Int = AbiturBWRules.supportedCohorts.lowerBound,
        oralSubjects: [SubjectID] = [],
        besondereLernleistung: BesondereLernleistung? = nil,
        projectionOverrides: [CourseKey: Int] = [:],
        examAssumptions: [SubjectID: ExamAssumption] = [:]
    ) {
        self.stateVersion = stateVersion
        self.cohort = cohort
        self.oralSubjects = oralSubjects
        self.besondereLernleistung = besondereLernleistung
        self.projectionOverrides = projectionOverrides
        self.examAssumptions = examAssumptions
    }
}

/// Besondere Lernleistung (R-11, R-18). Only the entered parts; its Gesamtnote and placement
/// effect are computed in M3.
public struct BesondereLernleistung: Codable, Sendable, Hashable {
    public enum Placement: String, Codable, Sendable, Hashable {
        /// The optimizer picks the best placement (§6.5).
        case automatic
        case blockI
        case blockII
        case notCounted
    }

    /// Points of the two half-year courses (R-11), in order; fewer while not yet known.
    public var courseResults: [Int]
    public var documentation: Int?
    public var colloquium: Int?
    public var placement: Placement

    public init(
        courseResults: [Int] = [], documentation: Int? = nil, colloquium: Int? = nil,
        placement: Placement = .automatic
    ) {
        self.courseResults = courseResults
        self.documentation = documentation
        self.colloquium = colloquium
        self.placement = placement
    }
}

/// Points the user assumes for the Abitur exam parts of one subject, keyed by exam kind key
/// (`AbiturBWKeys.Kind`). Used by the projection (M4) until real results exist.
public struct ExamAssumption: Codable, Sendable, Hashable {
    public var points: [String: Int]

    public init(points: [String: Int] = [:]) {
        self.points = points
    }
}

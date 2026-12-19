import Foundation

/// A grading system: its scale, terms, course levels, assessment kinds, subject catalog and
/// calculations (PLAN §5.4). The core knows nothing about any particular system; everything
/// system-specific lives in one profile under `Profiles/<Name>/`.
///
/// Profiles are stateless `Sendable` values. Per-workspace settings live in the profile's own
/// state blob (`ProfileSelection.state`), which only the profile decodes.
public protocol GradingProfile: Sendable {
    var descriptor: ProfileDescriptor { get }
    var scale: GradeScale { get }
    var termTemplate: TermTemplate { get }
    var courseLevels: [CourseLevel] { get }
    var assessmentKinds: [AssessmentKind] { get }
    var subjectCatalog: [SubjectTemplate] { get }

    /// The profile state of a new workspace, as canonical JSON
    /// (`JSONCoding.makeCompactEncoder()`).
    func defaultState() -> Data

    /// The estimate for one course in one term from its graded assessments (D-03).
    /// The default is the weighted mean (`TermEstimateInput.weightedMean(on:)`).
    func termEstimate(_ input: TermEstimateInput) -> GradeEstimate?

    /// Errors and warnings about the workspace's setup (courses, exam subjects, …).
    func setupIssues(_ workspace: Workspace) -> [SetupIssue]

    /// The starting point of a new setup: `makeWorkspace` plus whatever the profile prefills
    /// (term dates, courses everyone takes).
    func makeSetupWorkspace(trackingStartedAt: Date, calendar: Calendar) -> Workspace

    /// Applies an edited setup (courses, term dates, the profile's setup choices) to
    /// `workspace`, leaving exams, grades and sessions alone.
    func applySetup(_ draft: Workspace, to workspace: inout Workspace)

    /// The profile's overall result, or `nil` if the profile has none.
    func qualification(
        _ workspace: Workspace, projection: ProjectionPolicy, calendar: Calendar
    ) -> QualificationReport?

    /// The value of every course as the Subjects page shows it: official, estimate, projected
    /// or missing, with the same projected numbers the profile's result uses.
    func gridValues(_ workspace: Workspace, calendar: Calendar) -> CourseValues

    /// The user's assumption stored under `key` (a `ReportAssumption.key` of this profile's
    /// report), `nil` if there is none.
    func assumption(for key: String, in selection: ProfileSelection) -> GradeValue?

    /// `selection` with the assumption under `key` set (or with `nil` removed); `nil` if the
    /// key or the value isn't one this profile accepts. Only the profile's state changes.
    func applyingAssumption(
        _ value: GradeValue?, for key: String, to selection: ProfileSelection
    ) -> ProfileSelection?
}

extension GradingProfile {
    public func termEstimate(_ input: TermEstimateInput) -> GradeEstimate? {
        input.weightedMean(on: scale)
    }

    public func makeSetupWorkspace(trackingStartedAt: Date, calendar: Calendar) -> Workspace {
        makeWorkspace(trackingStartedAt: trackingStartedAt)
    }

    /// A profile without assumptions in its report has none.
    public func assumption(for key: String, in selection: ProfileSelection) -> GradeValue? { nil }

    public func applyingAssumption(
        _ value: GradeValue?, for key: String, to selection: ProfileSelection
    ) -> ProfileSelection? { nil }

    public func applySetup(_ draft: Workspace, to workspace: inout Workspace) {
        workspace.adoptSetupFacts(from: draft)
        workspace.profile = draft.profile
        workspace.removeUnenrolledSubjects()
    }

    public func gridValues(_ workspace: Workspace, calendar: Calendar) -> CourseValues {
        courseValues(workspace, policy: .projectMissing, calendar: calendar)
    }

    public func assessmentKind(_ key: String) -> AssessmentKind? {
        assessmentKinds.first { $0.key == key }
    }

    public func courseLevel(_ key: String) -> CourseLevel? {
        courseLevels.first { $0.key == key }
    }

    public func catalogEntry(_ key: String) -> SubjectTemplate? {
        subjectCatalog.first { $0.key == key }
    }

    /// The estimate input from assessments the caller has already narrowed to one course
    /// (one subject in one term). Leaves out cancelled and ungraded assessments, final exams
    /// and assessments of a kind this profile doesn't define. The weight is the assessment's
    /// own, else its kind's default (D-03).
    public func estimateInput(for assessments: [Assessment]) -> TermEstimateInput {
        let entries = assessments.compactMap { assessment -> TermEstimateInput.Entry? in
            guard !assessment.isCancelled, let grade = assessment.grade,
                let kind = assessmentKind(assessment.kindKey), !kind.isFinalExam
            else { return nil }
            return TermEstimateInput.Entry(grade: grade, weight: assessment.weight ?? kind.defaultWeight)
        }
        return TermEstimateInput(entries: entries)
    }

    /// `true` if `selection` names this profile and rule set.
    public func matches(_ selection: ProfileSelection) -> Bool {
        selection.profileID == descriptor.id && selection.rulesetVersion == descriptor.rulesetVersion
    }

    /// A new, empty selection of this profile with its default state.
    public func makeSelection() -> ProfileSelection {
        ProfileSelection(
            profileID: descriptor.id, rulesetVersion: descriptor.rulesetVersion,
            state: defaultState())
    }

    /// A new workspace for this profile: default state and the terms of the term template,
    /// named in the current app language. No subjects, courses or exams yet.
    public func makeWorkspace(trackingStartedAt: Date) -> Workspace {
        Workspace(
            profile: makeSelection(),
            terms: termTemplate.terms.map { Term(index: $0.index, name: String(localized: $0.name)) },
            trackingStartedAt: trackingStartedAt)
    }
}

// MARK: - Descriptor types

/// Who a profile is (PLAN §5.4).
public struct ProfileDescriptor: Sendable, Equatable {
    /// Stable identifier stored in every workspace, e.g. "de.bw.gymnasium".
    public let id: String
    /// The rule set within the profile; stored with the workspace.
    public let rulesetVersion: String
    public let name: LocalizedStringResource
    /// ISO 3166 code of the region the rules belong to, if any (e.g. "DE-BW").
    public let region: String?

    public init(id: String, rulesetVersion: String, name: LocalizedStringResource, region: String?) {
        self.id = id
        self.rulesetVersion = rulesetVersion
        self.name = name
        self.region = region
    }
}

/// The terms a workspace of this profile has, in order.
public struct TermTemplate: Sendable, Equatable {
    public struct Entry: Sendable, Equatable {
        /// 1-based, matches `Term.index`.
        public let index: Int
        public let name: LocalizedStringResource
    }

    public let terms: [Entry]

    /// Terms numbered 1…n in the given order.
    public init(names: [LocalizedStringResource]) {
        terms = names.enumerated().map { Entry(index: $0.offset + 1, name: $0.element) }
    }
}

/// A level a subject can be taken at in a term (`Enrollment.levelKey`).
public struct CourseLevel: Sendable, Equatable {
    public let key: String
    public let name: LocalizedStringResource

    public init(key: String, name: LocalizedStringResource) {
        self.key = key
        self.name = name
    }
}

/// A kind of graded work (`Assessment.kindKey`).
public struct AssessmentKind: Sendable, Equatable {
    public let key: String
    public let name: LocalizedStringResource
    /// Weight in the term estimate when the assessment has none of its own (D-03).
    public let defaultWeight: Rational
    /// Default for `Assessment.isStudyTarget`.
    public let isStudyTarget: Bool
    /// A final (qualification) exam: not part of any term estimate.
    public let isFinalExam: Bool

    public init(
        key: String, name: LocalizedStringResource, defaultWeight: Rational,
        isStudyTarget: Bool, isFinalExam: Bool
    ) {
        self.key = key
        self.name = name
        self.defaultWeight = defaultWeight
        self.isStudyTarget = isStudyTarget
        self.isFinalExam = isFinalExam
    }
}

/// An entry of the profile's subject catalog (`Subject.catalogKey`).
public struct SubjectTemplate: Sendable, Equatable {
    public let key: String
    public let name: LocalizedStringResource
    public let shortName: LocalizedStringResource?
    /// Profile-defined tags the profile's rules read; the core never interprets them.
    public let tags: Set<String>

    public init(
        key: String, name: LocalizedStringResource, shortName: LocalizedStringResource? = nil,
        tags: Set<String>
    ) {
        self.key = key
        self.name = name
        self.shortName = shortName
        self.tags = tags
    }
}

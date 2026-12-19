import Foundation
@testable import SteadyCore

/// Test-only profile (PLAN D-27, §5.4): German school grades 1–6, lower is better, plain
/// mean, no qualification. It proves the core works with a grading system that is nothing
/// like the shipped one.
struct TestGrades16Profile: GradingProfile {
    static let profileID = "test.grades16"

    var descriptor: ProfileDescriptor {
        ProfileDescriptor(
            id: Self.profileID, rulesetVersion: "v1",
            name: LocalizedStringResource("test.grades16.name", defaultValue: "Grades 1–6 (test)"),
            region: nil)
    }

    var scale: GradeScale {
        // 1…6 is a valid range, so this cannot throw.
        try! GradeScale(id: "test.grades.1-6", domain: .integers(1...6), direction: .lowerIsBetter)
    }

    var termTemplate: TermTemplate {
        TermTemplate(names: [
            LocalizedStringResource("test.grades16.term.1", defaultValue: "Semester 1"),
            LocalizedStringResource("test.grades16.term.2", defaultValue: "Semester 2"),
        ])
    }

    var courseLevels: [CourseLevel] {
        [CourseLevel(key: "standard", name: LocalizedStringResource("test.grades16.level", defaultValue: "Standard"))]
    }

    var assessmentKinds: [AssessmentKind] {
        [
            AssessmentKind(
                key: "exam", name: LocalizedStringResource("test.grades16.exam", defaultValue: "Exam"),
                defaultWeight: Rational(2), isStudyTarget: true, isFinalExam: false),
            AssessmentKind(
                key: "quiz", name: LocalizedStringResource("test.grades16.quiz", defaultValue: "Quiz"),
                defaultWeight: .one, isStudyTarget: false, isFinalExam: false),
            AssessmentKind(
                key: "final", name: LocalizedStringResource("test.grades16.final", defaultValue: "Final"),
                defaultWeight: .one, isStudyTarget: true, isFinalExam: true),
        ]
    }

    var subjectCatalog: [SubjectTemplate] {
        [
            SubjectTemplate(key: "maths", name: LocalizedStringResource("test.grades16.maths", defaultValue: "Maths"), tags: []),
            SubjectTemplate(key: "history", name: LocalizedStringResource("test.grades16.history", defaultValue: "History"), tags: []),
        ]
    }

    func defaultState() -> Data {
        Data(#"{"stateVersion":1}"#.utf8)
    }

    /// Plain mean: this profile ignores weights (overrides the weighted default).
    func termEstimate(_ input: TermEstimateInput) -> GradeEstimate? {
        input.mean(on: scale)
    }

    func setupIssues(_ workspace: Workspace) -> [SetupIssue] { [] }

    func qualification(
        _ workspace: Workspace, projection: ProjectionPolicy, calendar: Calendar
    ) -> QualificationReport? { nil }
}

extension ProfileRegistry {
    /// The test profile only: generic core tests never name a shipped profile.
    static let testOnly = ProfileRegistry(profiles: [TestGrades16Profile()])
}

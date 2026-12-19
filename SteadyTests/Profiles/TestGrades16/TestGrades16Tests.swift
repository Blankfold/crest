import Foundation
import Testing
@testable import SteadyCore

/// The generic flows run with a lower-is-better profile (PLAN §5.4).
@Suite struct TestGrades16Tests {
    let profile = TestGrades16Profile()
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func scaleNormalizesLowerIsBetter() {
        #expect(profile.scale.normalized(.integer(1)) == 1)
        #expect(profile.scale.normalized(.integer(6)) == 0)
        #expect(profile.scale.normalized(.integer(2)) == 0.8)
        #expect(profile.scale.normalized(.integer(0)) == nil)
        #expect(profile.scale.values.first == .integer(6))   // worst first
    }

    @Test func overriddenEstimateIgnoresWeights() {
        let subject = SubjectID()
        let assessments = [
            Assessment(subjectID: subject, kindKey: "exam", date: t0, grade: .integer(1)),
            Assessment(subjectID: subject, kindKey: "quiz", date: t0, grade: .integer(4)),
            Assessment(subjectID: subject, kindKey: "exam", date: t0, weight: Rational(5), grade: .integer(2)),
            Assessment(subjectID: subject, kindKey: "final", date: t0, grade: .integer(6)),   // final exam
        ]
        let input = profile.estimateInput(for: assessments)
        #expect(input.entries.count == 3)
        // (1 + 4 + 2) / 3, not the weighted (2·1 + 1·4 + 5·2) / 8.
        #expect(profile.termEstimate(input) == GradeEstimate(Rational(7, 3)!))
    }

    @Test func newWorkspaceHasTheTemplateTermsAndDefaultState() throws {
        let workspace = profile.makeWorkspace(trackingStartedAt: t0)
        #expect(workspace.terms.map(\.index) == [1, 2])
        #expect(workspace.terms.map(\.name) == ["Semester 1", "Semester 2"])
        #expect(workspace.profile.profileID == TestGrades16Profile.profileID)
        #expect(workspace.profile.state == profile.defaultState())
        #expect(workspace.subjects.isEmpty && workspace.assessments.isEmpty)
        #expect(ProfileRegistry.testOnly.profile(for: workspace.profile) != nil)
    }

    @Test func noQualificationAndNoSetupIssues() {
        let workspace = profile.makeWorkspace(trackingStartedAt: t0)
        #expect(profile.qualification(workspace, projection: .projectMissing, calendar: .gregorian("Europe/Berlin")) == nil)
        #expect(profile.setupIssues(workspace).isEmpty)
    }

    @Test func workspaceSurvivesStoreRoundTrip() async throws {
        try await withTemporaryDirectory { dir in
            var workspace = profile.makeWorkspace(trackingStartedAt: t0)
            let maths = Subject(name: "Maths", catalogKey: "maths")
            workspace.subjects = [maths]
            workspace.assessments = [
                Assessment(subjectID: maths.id, termID: workspace.terms[0].id, kindKey: "exam",
                           date: t0, grade: .integer(2)),
            ]
            let store = Store(directory: dir, registry: .testOnly, clock: FixedClock(now: t0, timeZone: .gmt))
            #expect(try await store.load() == .empty(latestBackup: nil))
            try await store.save(workspace)

            let reopened = Store(directory: dir, registry: .testOnly, clock: FixedClock(now: t0, timeZone: .gmt))
            #expect(try await reopened.load() == .loaded(workspace))
        }
    }
}

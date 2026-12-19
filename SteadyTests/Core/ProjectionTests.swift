import Foundation
import Testing
@testable import SteadyCore

/// The generic fill policy (D-04) and provenance, run with the test-only profile (grades 1–6,
/// lower is better, plain mean): nothing here depends on a shipped profile.
@Suite struct ProjectionTests {
    let profile = TestGrades16Profile()
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    struct Setup {
        var workspace: Workspace
        let maths: SubjectID
        let history: SubjectID
        let art: SubjectID
        let term1: TermID
        let term2: TermID

        func key(_ subject: SubjectID, _ term: TermID) -> CourseKey { CourseKey(subjectID: subject, termID: term) }

        mutating func graded(_ subject: SubjectID, _ term: TermID?, _ grade: Int, kind: String = "exam") {
            workspace.assessments.append(Assessment(
                subjectID: subject, termID: term, kindKey: kind, date: workspace.trackingStartedAt,
                grade: .integer(grade)))
        }
    }

    /// Maths and History in both semesters, Art only in semester 2. Maths: exam 2 and quiz 3 in
    /// semester 1. Nothing else.
    func setup() -> Setup {
        var workspace = profile.makeWorkspace(trackingStartedAt: t0)
        let maths = Subject(name: "Maths"), history = Subject(name: "History"), art = Subject(name: "Art")
        workspace.subjects = [maths, history, art]
        let (term1, term2) = (workspace.terms[0].id, workspace.terms[1].id)
        for (subject, term) in [(maths.id, term1), (maths.id, term2), (history.id, term1), (history.id, term2),
                                (art.id, term2), (maths.id, term1)] {   // a repeated enrollment is ignored
            workspace.enrollments.append(Enrollment(subjectID: subject, termID: term, levelKey: "standard"))
        }
        var setup = Setup(workspace: workspace, maths: maths.id, history: history.id, art: art.id,
                          term1: term1, term2: term2)
        setup.graded(maths.id, term1, 2)
        setup.graded(maths.id, term1, 3, kind: "quiz")
        return setup
    }

    @Test func fillsMissingCoursesFromTheSubjectAverage() {
        let s = setup()
        let values = profile.courseValues(s.workspace, policy: .projectMissing, calendar: .gregorian("Europe/Berlin"))
        let half = GradeEstimate(Rational(5, 2)!)
        #expect(values.courses == [s.key(s.maths, s.term1), s.key(s.maths, s.term2), s.key(s.history, s.term1),
                                   s.key(s.history, s.term2), s.key(s.art, s.term2)])
        #expect(values[s.key(s.maths, s.term1)] == .estimate(half))
        #expect(values[s.key(s.maths, s.term2)] == .projected(half, .subjectAverage))
        // No data: no basis yet, never 0 (or 6).
        #expect(values[s.key(s.history, s.term1)] == .missing)
        #expect(values[s.key(s.art, s.term1)] == .missing)   // not enrolled
        #expect(values.subjectAverages == [s.maths: half])
        #expect(values.provenance == Provenance(estimateCount: 1, projectedCount: 1, missingCount: 3))
    }

    @Test func knownValuesOnlyLeavesGapsOpen() {
        let s = setup()
        let overrides = [s.key(s.history, s.term2): GradeValue.integer(4)]
        let values = profile.courseValues(s.workspace, policy: .knownValuesOnly, overrides: overrides, calendar: .gregorian("Europe/Berlin"))
        #expect(values[s.key(s.maths, s.term2)] == .missing)
        #expect(values[s.key(s.history, s.term2)] == .missing)
        #expect(values.provenance == Provenance(estimateCount: 1, projectedCount: 0, missingCount: 4))
    }

    @Test func precedenceIsOfficialEstimateOverrideAverage() {
        var s = setup()
        s.workspace.termResults.append(TermResult(subjectID: s.maths, termID: s.term1, grade: .integer(1)))
        s.graded(s.history, s.term1, 4)
        let overrides: [CourseKey: GradeValue] = [
            s.key(s.maths, s.term1): .integer(6),    // loses to the official grade
            s.key(s.history, s.term1): .integer(6),  // loses to the estimate
            s.key(s.history, s.term2): .integer(2),  // beats the average
            s.key(s.art, s.term2): .integer(9),      // not on the scale: ignored
        ]
        let values = profile.courseValues(s.workspace, policy: .projectMissing, overrides: overrides, calendar: .gregorian("Europe/Berlin"))
        #expect(values[s.key(s.maths, s.term1)] == .official(.integer(1)))
        #expect(values[s.key(s.maths, s.term2)] == .projected(GradeEstimate(Rational(1)), .subjectAverage))
        #expect(values[s.key(s.history, s.term1)] == .estimate(GradeEstimate(Rational(4))))
        #expect(values[s.key(s.history, s.term2)] == .projected(GradeEstimate(Rational(2)), .override))
        #expect(values[s.key(s.art, s.term2)] == .missing)
    }

    @Test func averageUsesEachCoursesOfficialGradeElseItsEstimate() {
        var s = setup()
        s.workspace.enrollments.append(Enrollment(subjectID: s.art, termID: s.term1, levelKey: "standard"))
        s.workspace.termResults.append(TermResult(subjectID: s.art, termID: s.term1, grade: .integer(1)))
        s.graded(s.art, s.term1, 5)     // ignored: the official grade wins
        s.workspace.terms.append(Term(index: 3, name: "Extra"))
        let term3 = s.workspace.terms[2].id
        s.workspace.enrollments.append(Enrollment(subjectID: s.art, termID: term3, levelKey: "standard"))
        s.graded(s.art, s.term2, 4)
        let values = profile.courseValues(s.workspace, policy: .projectMissing, calendar: .gregorian("Europe/Berlin"))
        // (official 1 + estimate 4) / 2
        #expect(values.subjectAverages[s.art] == GradeEstimate(Rational(5, 2)!))
        #expect(values[s.key(s.art, term3)] == .projected(GradeEstimate(Rational(5, 2)!), .subjectAverage))
    }

    @Test func invalidOfficialGradesAndUntermedWorkAreLeftOut() {
        var s = setup()
        s.workspace.termResults.append(TermResult(subjectID: s.history, termID: s.term1, grade: .integer(0)))
        s.graded(s.history, nil, 1)   // no term yet: not part of any course
        let values = profile.courseValues(s.workspace, policy: .projectMissing, calendar: .gregorian("Europe/Berlin"))
        #expect(values[s.key(s.history, s.term1)] == .missing)
    }

    @Test func provenanceCountsStatesAndPicksTheWeakestKind() {
        #expect(Provenance(states: []).kind == .official)
        #expect(Provenance(states: [.official, .estimate]).kind == .containsEstimates)
        #expect(Provenance(states: [.estimate, .projected, .official]).kind == .containsProjections)
        let mixed = Provenance(states: [.projected, nil, .estimate, nil, .official])
        #expect(mixed == Provenance(estimateCount: 1, projectedCount: 1, missingCount: 2))
        #expect(mixed.kind == .incomplete)
    }

    @Test func weakestState() {
        #expect(ValueState.weakest([]) == .official)
        #expect(ValueState.weakest([.official, .estimate, .official]) == .estimate)
        #expect(ValueState.weakest([.estimate, .projected, .official]) == .projected)
    }

    @Test func courseValueStateAndNumber() {
        let e = GradeEstimate(Rational(7, 2)!)
        #expect(CourseValue.official(.integer(2)).state == .official)
        #expect(CourseValue.estimate(e).numericValue == Rational(7, 2)!)
        #expect(CourseValue.projected(e, .override).state == .projected)
        #expect(CourseValue.missing.state == nil && CourseValue.missing.numericValue == nil)
        #expect(CourseValue.official(.symbol("A")).numericValue == nil)
    }
}

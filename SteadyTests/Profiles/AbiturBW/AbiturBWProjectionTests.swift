import Foundation
import Testing
@testable import SteadyCore

/// M4: the projection (D-04), provenance and the report (§7.3).
@Suite struct AbiturBWProjectionTests {
    typealias F = AbiturBWWorkspaceFixture
    typealias K = AbiturBWKeys.Subject
    typealias Kind = AbiturBWKeys.Kind
    typealias Reason = AbiturBWCountReason

    func estimate(_ n: Int, _ d: Int = 1) -> CourseValue { .estimate(GradeEstimate(Rational(n, d)!)) }
    func average(_ n: Int, _ d: Int = 1) -> CourseValue { .projected(GradeEstimate(Rational(n, d)!), .subjectAverage) }
    func override(_ points: Int) -> CourseValue { .projected(GradeEstimate(Rational(points)), .override) }

    // MARK: F2 with only three Klausuren

    @Test func f2WithThreeKlausurenProjectsOnlyWhatHasABasis() throws {
        let f = F.f2()
        #expect(f.profile.setupIssues(f.current).isEmpty)
        let p = try f.projection()

        #expect(p.course(f.course(K.deutsch, 1)) == AbiturBWCourseValue(value: estimate(13), points: 13))
        #expect(p.course(f.course(K.deutsch, 2)) == AbiturBWCourseValue(value: average(13), points: 13))
        #expect(p.course(f.course(K.chemie, 4)) == AbiturBWCourseValue(value: average(10), points: 10))
        #expect(p.course(f.course(K.gemeinschaftskunde, 3)) == AbiturBWCourseValue(value: average(8), points: 8))
        // No data: no basis yet, never 0.
        #expect(p.course(f.course(K.mathematik, 1)) == AbiturBWCourseValue(value: .missing, points: nil))
        #expect(p.course(f.course(K.astronomie, 3)).value == .missing)

        // Exam defaults (D-04): written = the Leistungsfach's average; oral without basis: missing.
        #expect(p.examSubject(f[K.deutsch])?.parts[Kind.written]
                == AbiturBWExamPartValue(points: 13, source: .subjectAverage))
        #expect(p.examSubject(f[K.deutsch])?.result == 52)
        #expect(p.examSubject(f[K.mathematik])?.missingParts == [Kind.oral])
        #expect(p.examSubject(f[K.mathematik])?.result == nil)

        #expect(p.outcome == nil)
        guard case .missingCoursePoints(let missing)? = p.calculationError else {
            Issue.record("Expected missing course points, got \(String(describing: p.calculationError))")
            return
        }
        #expect(missing.count == 32)

        // 44 courses: 3 estimates, 9 projected, 32 missing; exam parts: 3 projected, 2 missing.
        #expect(p.provenance == Provenance(estimateCount: 3, projectedCount: 12, missingCount: 34))
        #expect(p.provenance.kind == .incomplete)
    }

    @Test func f2WithThreeKlausurenGivesAnOpenReport() throws {
        let f = F.f2()
        let report = try #require(f.report())
        #expect(report.headline.amount == .missing)
        #expect(report.total(AbiturBWReport.totalSectionID, "abiturbw.report.total")?.amount == .missing)
        #expect(report.total(AbiturBWReport.blockISectionID, "abiturbw.report.blockI")?.amount == .missing)
        #expect(report.checks.count == 9)
        #expect(report.checks.allSatisfy { $0.status == .open })
        #expect(report.check(.blockIMinimum)?.explanation.key == "abiturbw.check.blockI.minimum.open")
        #expect(report.provenance.missingCount == 34)

        let blockI = try #require(report.section(AbiturBWReport.blockISectionID))
        let mathe = try #require(blockI.row(f[K.mathematik]))
        #expect(mathe.cells.allSatisfy { $0?.amount == .missing && $0?.counting == .notApplicable })
        let deutsch = try #require(blockI.row(f[K.deutsch]))
        #expect(deutsch.cells[0]?.bare == ReportCell(amount: .decimal(13, fractionDigits: 1), state: .estimate,
                                             counting: .notApplicable))
        #expect(deutsch.cells[1]?.bare == ReportCell(amount: .grade(.integer(13)), state: .projected, counting: .notApplicable))
        #expect(deutsch.note == nil)
        let astronomy = try #require(blockI.row(f[K.astronomie]))
        #expect(astronomy.cells[0] == nil && astronomy.cells[1] == nil)   // not taken in Hj 1 and 2
    }

    @Test func knownValuesOnlyProjectsNothing() throws {
        var f = F.f2()
        f.override(K.mathematik, 2, 12)
        let p = try f.projection(.knownValuesOnly)
        #expect(p.course(f.course(K.deutsch, 1)).value == estimate(13))
        #expect(p.course(f.course(K.deutsch, 2)).value == .missing)
        #expect(p.course(f.course(K.mathematik, 2)).value == .missing)       // override ignored
        #expect(p.examSubject(f[K.deutsch])?.missingParts == [Kind.written])
        #expect(p.provenance == Provenance(estimateCount: 3, projectedCount: 0, missingCount: 41 + 5))
    }

    // MARK: F2 complete (snapshot)

    @Test func f2CompleteSnapshot() throws {
        let f = F.f2Complete()
        let p = try f.projection()
        let outcome = try #require(p.outcome)

        #expect(outcome.selection.doubled == [f[K.deutsch], f[K.chemie]])
        #expect(outcome.bllPlacement == .none)
        let excluded = Set(p.plan.courses).subtracting(outcome.selection.counted.keys)
        #expect(excluded == [f.course(K.religionEv, 3), f.course(K.religionEv, 4),
                             f.course(K.musik, 3), f.course(K.musik, 4)])
        let counted = outcome.selection.counted
        #expect(counted.count == 40)
        #expect(counted.filter { $0.value != .free }.count == 32)   // PLAN §6.6: mandatory set 32
        #expect(counted[f.course(K.mathematik, 1)] == .mathematik)
        #expect(counted[f.course(K.franzoesisch, 2)] == .foreignLanguage)
        #expect(counted[f.course(K.informatik, 3)] == .secondForeignLanguageOrScience)   // V-10
        #expect(counted[f.course(K.geographie, 2)] == .geographieGemeinschaftskunde)   // V-09
        #expect(counted[f.course(K.musik, 1)] == .kunstMusik)
        #expect(counted[f.course(K.musik, 2)] == .kunstMusik)
        #expect(counted[f.course(K.sport, 4)] == .free)
        #expect(counted[f.course(K.astronomie, 3)] == .free)
        #expect(counted[f.course(K.religionEv, 1)] == .free)
        #expect(counted[f.course(K.religionEv, 2)] == .free)

        // Counted 416, doubled Deutsch 52 + Chemie 40: P = 508, E_I = 40 · 508 / 48 = 423.33 → 423.
        #expect(outcome.blockI.weightedPoints == 508)
        #expect(outcome.blockI.result == 423)
        // Deutsch 4·13, Chemie 4·10, GK 4·8, Mathe oral 4·9, Französisch oral 4·10.
        #expect(outcome.blockII?.result == 200)
        #expect(outcome.total == 623)
        #expect(outcome.finalGrade == Rational(22, 10))
        #expect(outcome.passed)
        #expect(p.calculationError == nil)

        // 11 estimates (Hj 1), 33 projected courses (2 of them overrides), 5 projected exam parts.
        #expect(p.provenance == Provenance(estimateCount: 11, projectedCount: 38, missingCount: 0))
        #expect(p.provenance.kind == .containsProjections)
        #expect(p.course(f.course(K.astronomie, 3)).value == override(12))
    }

    @Test func f2CompleteReport() throws {
        let f = F.f2Complete()
        let report = try #require(f.report())
        #expect(report.headline.amount == .decimal(Rational(22, 10)!, fractionDigits: 1))
        #expect(report.headline.state == .projected)
        #expect(report.headline.label.key == "abiturbw.report.grade")
        #expect(report.provenance == Provenance(estimateCount: 11, projectedCount: 38, missingCount: 0))

        let blockI = try #require(report.section(AbiturBWReport.blockISectionID))
        #expect(blockI.columns.map(\.key) == ["abiturbw.term.1", "abiturbw.term.2", "abiturbw.term.3", "abiturbw.term.4"])
        #expect(blockI.rows.count == 12)
        let deutsch = try #require(blockI.row(f[K.deutsch]))
        #expect(deutsch.label == .verbatim(K.deutsch))
        #expect(deutsch.note?.key == "abiturbw.report.doubled")
        #expect(deutsch.cells[0]?.bare == ReportCell(amount: .decimal(13, fractionDigits: 1), state: .estimate,
                                             counting: .counted, multiplier: 2))
        #expect(blockI.row(f[K.gemeinschaftskunde])?.note == nil)
        let religion = try #require(blockI.row(f[K.religionEv]))
        #expect(religion.cells.map { $0?.counting } == [.counted, .counted, .notCounted, .notCounted])
        #expect(blockI.row(f[K.astronomie])?.cells[2]?.bare
                == ReportCell(amount: .grade(.integer(12)), state: .projected, counting: .counted))
        #expect(blockI.totals.map(\.amount) == [.points(508), .points(423)])
        #expect(blockI.totals.last?.outOf == 600)

        let blockII = try #require(report.section(AbiturBWReport.blockIISectionID))
        #expect(blockII.columns.map(\.key) == ["abiturbw.report.part.written", "abiturbw.report.part.oral",
                                               "abiturbw.report.part.result"])
        #expect(blockII.rows.map(\.id) == [K.deutsch, K.chemie, K.gemeinschaftskunde, K.mathematik, K.franzoesisch]
            .map { f[$0].rawValue.uuidString })
        let mathe = try #require(blockII.row(f[K.mathematik]))
        #expect(mathe.note?.key == "abiturbw.report.role.oral")
        #expect(mathe.cells.map { $0?.bare } == [nil, ReportCell(amount: .grade(.integer(9)), state: .projected, counting: .notApplicable),
                                  ReportCell(amount: .points(36), state: .projected, counting: .counted)])
        #expect(blockII.totals.map(\.amount) == [.points(200)])

        let total = try #require(report.section(AbiturBWReport.totalSectionID))
        #expect(total.totals.map(\.amount) == [.points(623), .decimal(Rational(22, 10)!, fractionDigits: 1)])
        #expect(total.totals.first?.outOf == 900)

        #expect(report.checks.map(\.id) == AbiturBWCheck.ID.allCases.map(\.rawValue))
        #expect(report.checks.allSatisfy { $0.status == .passed })
        let blockICheck = try #require(report.check(.blockIMinimum))
        #expect(blockICheck.explanation.key == "abiturbw.check.blockI.minimum")
        #expect(String(localized: blockICheck.explanation) == "Block I: 423 points (at least 200 needed).")
        #expect(blockICheck.ruleRefs == ["R-10", "R-12"])
        #expect(report.check(.noZeroCompulsoryCourse)?.ruleRefs == ["R-12", "V-06", "V-16"])
    }

    @Test func reportUpdatesWhenOneValueChanges() throws {
        var f = F.f2Complete()
        let before = try #require(f.report())
        // Sport's Klausur 13 → 3: Sport drops out of the free slots; Religion and Musik fill them.
        let index = try #require(f.workspace.assessments.firstIndex {
            $0.subjectID == f[K.sport] && $0.grade == .integer(13)
        })
        f.workspace.assessments[index].grade = .integer(3)
        let after = try #require(f.report())
        #expect(before != after)

        let outcome = try #require(try f.projection().outcome)
        let excluded = Set(try f.projection().plan.courses).subtracting(outcome.selection.counted.keys)
        #expect(excluded == Set((1...4).map { f.course(K.sport, $0) }))
        // Counted 406, P = 498, E_I = 415; total 615 → 2,2.
        #expect(outcome.blockI.weightedPoints == 498)
        #expect(outcome.blockI.result == 415)
        #expect(after.headline.amount == .decimal(Rational(22, 10)!, fractionDigits: 1))
        #expect(after.check(.blockIMinimum)?.status == .passed)
    }

    @Test func aFailingCheckIsReported() throws {
        var f = F.f2Complete()
        // Chemie 10 → 4 in Hj 1: all four Chemie courses below 5 > 3 Leistungsfach courses (R-12).
        let index = try #require(f.workspace.assessments.firstIndex { $0.subjectID == f[K.chemie] })
        f.workspace.assessments[index].grade = .integer(4)
        let report = try #require(f.report())
        let check = try #require(report.check(.underpointLeistungsfachCourses))
        #expect(check.status == .failed)
        #expect(String(localized: check.explanation)
                == "Counted advanced courses below 5 points: 4 (at most 3 allowed).")
        #expect(report.check(.underpointCourses)?.status == .passed)
    }

    // MARK: D-04 precedence

    @Test func anOverrideBeatsTheAverage() throws {
        var f = F.f2Complete()
        f.override(K.mathematik, 3, 14)
        let p = try f.projection()
        #expect(p.course(f.course(K.mathematik, 3)) == AbiturBWCourseValue(value: override(14), points: 14))
        #expect(p.course(f.course(K.mathematik, 2)).value == average(9))
        // The exam default uses known courses only (D-04), so the override doesn't move it.
        #expect(p.examSubject(f[K.mathematik])?.parts[Kind.oral]?.points == 9)
        // Mathe counts in all four half-years: +5 → P 513, E_I = 427.5 → 428 (V-01).
        #expect(p.outcome?.blockI.weightedPoints == 513)
        #expect(p.outcome?.blockI.result == 428)
    }

    @Test func anEstimateBeatsAnOverride() throws {   // owner decision 2026-12-16
        var f = F.f2Complete()
        f.override(K.deutsch, 1, 5)
        #expect(try f.projection().course(f.course(K.deutsch, 1)).value == estimate(13))
    }

    @Test func anOfficialGradeBeatsTheEstimate() throws {
        var f = F.f2Complete()
        f.official(K.mathematik, 1, 12)   // the Klausur was 9
        let p = try f.projection()
        #expect(p.course(f.course(K.mathematik, 1)) == AbiturBWCourseValue(value: .official(.integer(12)), points: 12))
        #expect(p.course(f.course(K.mathematik, 2)).value == average(12))
        #expect(p.examSubject(f[K.mathematik])?.result == 48)
        #expect(p.provenance.estimateCount == 10)
    }

    @Test func subjectAverageUsesEachCoursesOfficialGradeElseItsEstimate() throws {   // owner decision 2026-12-16
        var f = F.f2Complete()
        f.official(K.mathematik, 1, 8)
        f.graded(K.mathematik, 2, 12)
        let p = try f.projection()
        #expect(p.course(f.course(K.mathematik, 3)).value == average(10))
    }

    @Test func estimatesAndAveragesBecomeWholePointsHalfUp() throws {   // owner decision 2026-12-16
        #expect(AbiturBWProjection.wholePoints(Rational(19, 2)!) == 10)
        #expect(AbiturBWProjection.wholePoints(Rational(28, 3)!) == 9)
        #expect(AbiturBWProjection.wholePoints(Rational(29, 3)!) == 10)

        var f = F.f2Complete()
        f.graded(K.mathematik, 2, 10)                                     // Hj 2: 10 → average (9 + 10) / 2
        f.graded(K.franzoesisch, 2, 10)
        f.graded(K.franzoesisch, 2, 11, kind: Kind.test)                   // (10 + 5.5) / 1.5 = 31/3
        let p = try f.projection()
        #expect(p.course(f.course(K.mathematik, 3)) == AbiturBWCourseValue(value: average(19, 2), points: 10))
        #expect(p.course(f.course(K.franzoesisch, 2)) == AbiturBWCourseValue(value: estimate(31, 3), points: 10))
        #expect(p.examSubject(f[K.mathematik])?.parts[Kind.oral]?.points == 10)

        let report = try #require(f.report())
        let row = try #require(report.section(AbiturBWReport.blockISectionID)?.row(f[K.franzoesisch]))
        #expect(row.cells[1]?.amount == .decimal(Rational(31, 3)!, fractionDigits: 1))   // shown ≈ 10,3
    }

    @Test func assessmentsWithoutATermAreNotPartOfAnEstimate() throws {
        var f = F.f2()
        f.workspace.assessments.append(Assessment(
            subjectID: f[K.mathematik], kindKey: Kind.klausur, date: f.day0, grade: .integer(12)))
        #expect(try f.projection().course(f.course(K.mathematik, 1)).value == .missing)
    }

    // MARK: Exam parts

    @Test func examPartsResultBeatsAssumptionBeatsAverage() throws {
        var f = F.f2Complete()
        f.examResult(K.deutsch, Kind.written, 8, daysLater: 1)
        f.examResult(K.deutsch, Kind.written, 14, daysLater: 2)     // the latest result counts
        f.assume(K.deutsch, Kind.written, 5)                        // a result beats it
        f.assume(K.chemie, Kind.written, 7)
        f.assume(K.mathematik, Kind.oralAdditional, 12)                   // only when assumed
        let p = try f.projection()
        #expect(p.examSubject(f[K.deutsch])?.parts[Kind.written] == AbiturBWExamPartValue(points: 14, source: .result))
        #expect(p.examSubject(f[K.deutsch])?.state == .official)
        #expect(p.examSubject(f[K.chemie])?.parts[Kind.written] == AbiturBWExamPartValue(points: 7, source: .assumption))
        #expect(p.examSubject(f[K.gemeinschaftskunde])?.parts[Kind.written]?.source == .subjectAverage)
        #expect(p.examSubject(f[K.gemeinschaftskunde])?.parts[Kind.oralAdditional] == nil)
        // V-17: (9 + 12) / 2 = 10.5 → 4 × 10.5 = 42.
        #expect(p.examSubject(f[K.mathematik])?.result == 42)
        // 56 + 28 + 32 + 42 + 40
        #expect(p.outcome?.blockII?.result == 198)
        // Deutsch written is official now; Mathe has one more projected part.
        #expect(p.provenance == Provenance(estimateCount: 11, projectedCount: 38, missingCount: 0))

        let known = try f.projection(.knownValuesOnly)
        #expect(known.examSubject(f[K.chemie])?.missingParts == [Kind.written])
        #expect(known.examSubject(f[K.mathematik])?.parts[Kind.oralAdditional] == nil)
    }

    @Test func everyRequiredPartIsProjected() throws {   // D-04 for R-15…R-17 parts
        var f = F.f2Complete()
        f.orals(K.mathematik, K.sport)   // Sport as oral subject has a practical part (R-17)
        let sport = try #require(try f.projection().examSubject(f[K.sport]))
        #expect(sport.parts[Kind.oral]?.points == 13)
        #expect(sport.parts[Kind.oralPractical]?.points == 13)
        #expect(sport.result == 52)

        let report = try #require(f.report())
        #expect(report.section(AbiturBWReport.blockIISectionID)?.columns.map(\.key)
                == ["abiturbw.report.part.written", "abiturbw.report.part.oral",
                    "abiturbw.report.part.oral.practical", "abiturbw.report.part.result"])
    }

    // MARK: F1 entered by hand

    @Test func f1EnteredAsOfficialGradesMatchesTheZeugnisMuster() throws {
        let f = F.f1()
        for policy in [ProjectionPolicy.knownValuesOnly, .projectMissing] {
            let p = try f.projection(policy)
            let outcome = try #require(p.outcome)
            #expect(outcome.blockI.weightedPoints == 452)
            #expect(outcome.blockI.result == 377)
            #expect(outcome.blockII?.result == 193)
            #expect(outcome.total == 570)
            #expect(p.provenance == Provenance(estimateCount: 0, projectedCount: 0))
            #expect(p.provenance.kind == .official)

            let report = try #require(f.report(policy))
            #expect(report.headline == ReportValue(
                label: report.headline.label, amount: .decimal(Rational(5, 2)!, fractionDigits: 1), state: .official))
            #expect(report.checks.allSatisfy { $0.status == .passed })
            let blockI = try #require(report.section(AbiturBWReport.blockISectionID))
            #expect(blockI.row(f[K.musik])?.cells.map { $0?.counting } == [.counted, .counted, .notCounted, .notCounted])
            #expect(blockI.row(f[K.deutsch])?.note?.key == "abiturbw.report.doubled")
            #expect(blockI.row(f[K.physik])?.note?.key == "abiturbw.report.doubled")
            #expect(blockI.row(f[K.sport])?.note == nil)
            let sport = try #require(report.section(AbiturBWReport.blockIISectionID)?.row(f[K.sport]))
            #expect(sport.cells.last??.amount == .points(40))
        }
    }

    @Test func blockIIsShownBeforeTheExams() throws {
        // After the Hj-4 report, before the exams: Block I is known, Block II is open.
        let f = F.f1(exams: false)
        let p = try f.projection(.knownValuesOnly)
        let outcome = try #require(p.outcome)
        #expect(outcome.blockI.result == 377)
        #expect(outcome.blockII == nil)
        // Exam parts: Deutsch, Physik written; Sport written + practical; Mathe, Geschichte oral.
        #expect(p.provenance == Provenance(estimateCount: 0, projectedCount: 0, missingCount: 6))

        let report = try #require(f.report(.knownValuesOnly))
        #expect(report.total(AbiturBWReport.blockISectionID, "abiturbw.report.blockI")?.amount == .points(377))
        #expect(report.total(AbiturBWReport.blockIISectionID, "abiturbw.report.blockII")?.amount == .missing)
        #expect(report.headline.amount == .missing)
        for id in AbiturBWCheck.ID.blockI { #expect(report.check(id)?.status == .passed) }
        for id in AbiturBWCheck.ID.blockII { #expect(report.check(id)?.status == .open) }
    }

    @Test func calculatorLeavesBlockIIOpenOnlyWhenAsked() throws {
        var fixture = AbiturBWFixture.f1()
        fixture.exams = [:]
        let outcome = try AbiturBWCalculator.calculate(fixture.plan, values: fixture.values, examsMayBeIncomplete: true)
        #expect(outcome.blockI.result == 377 && outcome.blockII == nil)
        #expect(throws: AbiturBWCalculationError.self) { try fixture.calculate() }
    }

    // MARK: BLL in the report

    @Test func bllInBlockIIsATotal() throws {
        var f = F.f2Complete()
        f.state.besondereLernleistung = BesondereLernleistung(
            courseResults: [12, 12], documentation: 12, colloquium: 12, placement: .blockI)
        let p = try f.projection()
        // 38 slots: free = Sport 4 + Astronomie 2; counted 394 + BLL 2 × 12 → 418; P 510 → 425.
        #expect(p.outcome?.bllPlacement == .blockI)
        #expect(p.outcome?.blockI.result == 425)
        let report = try #require(f.report())
        #expect(report.total(AbiturBWReport.blockISectionID, "abiturbw.report.bll.blockI")?.amount == .points(12))
    }

    @Test func bllInBlockIIReplacesAnOralSubject() throws {
        var f = F.f2Complete()
        f.state.besondereLernleistung = BesondereLernleistung(
            courseResults: [12, 12], documentation: 12, colloquium: 12, placement: .blockII)
        let report = try #require(f.report())
        let blockII = try #require(report.section(AbiturBWReport.blockIISectionID))
        let french = try #require(blockII.row(f[K.franzoesisch]))   // Mathe can't be replaced (R-18)
        #expect(french.note?.key == "abiturbw.report.role.replaced")
        #expect(french.cells.last??.counting == .notCounted)
        let bll = try #require(blockII.rows.last)
        #expect(bll.id == AbiturBWReport.bllRowID)
        #expect(bll.cells.last??.bare == ReportCell(amount: .points(48), state: .official, counting: .counted))
        #expect(blockII.totals.first?.amount == .points(200 - 40 + 48))
    }

    // MARK: Errors

    @Test func anUnreadableStateGivesNoReport() {
        var f = F.f2()
        var workspace = f.current
        workspace.profile.state = Data("{}".utf8)
        #expect(f.profile.qualification(workspace, projection: .projectMissing, calendar: .gregorian("Europe/Berlin")) == nil)
        f.state.cohort = 2031   // V-12
        #expect(f.report() == nil)
    }
}

@Suite("Abitur BW Subjects grid (M7)")
struct AbiturBWGridTests {
    private typealias K = AbiturBWKeys.Subject
    private let calendar = Calendar.gregorian("Europe/Berlin")

    @Test("Projected grid values are the whole points the report uses, overrides included")
    func projectedWholePoints() throws {
        var f = AbiturBWWorkspaceFixture.f2()
        f.graded(K.deutsch, 1, 12)   // ≈ 12,5 with the 13
        f.override(K.chemie, 3, 4)
        let grid = f.profile.gridValues(f.current, calendar: calendar)
        #expect(grid[f.courseKey(K.deutsch, 1)] == .estimate(GradeEstimate(try #require(Rational(25, 2)))))
        #expect(grid[f.courseKey(K.deutsch, 2)] == .projected(GradeEstimate(Rational(13)), .subjectAverage))
        #expect(grid[f.courseKey(K.chemie, 3)] == .projected(GradeEstimate(Rational(4)), .override))
        #expect(grid[f.courseKey(K.mathematik, 1)] == .missing)
    }
}

import Foundation
import Testing
@testable import SteadyCore

/// Fixtures F1 and F3 (PLAN §6.6) through the calculator and optimizer.
@Suite struct AbiturBWCalculatorTests {
    typealias K = AbiturBWKeys.Subject
    typealias L = AbiturBWKeys.Level

    // MARK: F1, Zeugnis Muster

    @Test func f1MatchesTheZeugnisMuster() throws {
        let f = AbiturBWFixture.f1()
        let outcome = try f.calculate()
        #expect(outcome.blockI.weightedPoints == 452)
        #expect(outcome.blockI.result == 377)
        #expect(outcome.blockII?.subjects.map(\.points) == [41, 44, 40, 28, 40])
        #expect(outcome.blockII?.result == 193)
        #expect(outcome.total == 570)
        #expect(outcome.finalGrade == Rational(5, 2))
        #expect(outcome.selection.doubled == [f[K.deutsch], f[K.physik]])
        #expect(outcome.bllPlacement == .none)
        #expect(outcome.passed)
        #expect(outcome.checks.count == 9 && outcome.checks.allSatisfy(\.passed))

        // Musik Hj 3/4 are not counted; Religion 9,9 (Hj 1/2) and LuT 9,9 (Hj 3/4) tie for the
        // last two slots, so only the totals and the forced exclusions are asserted.
        let excluded = outcome.excluded(from: f.plan)
        let musik: Set = [f.course(K.musik, 3), f.course(K.musik, 4)]
        let tied: Set = [f.course(K.religionEv, 1), f.course(K.religionEv, 2),
                         f.course(K.literaturTheater, 3), f.course(K.literaturTheater, 4)]
        #expect(excluded.count == 4)
        #expect(excluded.isSuperset(of: musik))
        #expect(excluded.subtracting(musik).isSubset(of: tied))
    }

    @Test func f1ExplainsWhyEachCourseCounts() throws {   // D-05
        let f = AbiturBWFixture.f1()
        let counted = try f.calculate().selection.counted
        func reason(_ key: String, _ halfYear: Int) -> AbiturBWCountReason? { counted[f.course(key, halfYear)] }
        #expect(reason(K.deutsch, 1) == .leistungsfach && reason(K.sport, 4) == .leistungsfach)
        #expect(reason(K.mathematik, 1) == .mathematik)          // also oral subject: R-06 order wins
        #expect(reason(K.geschichte, 2) == .geschichte)
        #expect(reason(K.englisch, 3) == .foreignLanguage)
        #expect(reason(K.biologie, 1) == .secondForeignLanguageOrScience)   // Physik + Biologie
        #expect(reason(K.gemeinschaftskunde, 4) == .geographieGemeinschaftskunde)
        #expect(reason(K.geographie, 3) == .geographieGemeinschaftskunde)
        #expect(reason(K.musik, 1) == .kunstMusik && reason(K.musik, 2) == .kunstMusik)
        #expect(reason(K.religionEv, 4) == .free && reason(K.literaturTheater, 1) == .free)
    }

    @Test func f1SetupHasNoIssues() {
        #expect(AbiturBWFixture.f1().setupIssues().isEmpty)
    }

    @Test func planIsBuiltFromAWorkspace() throws {
        let f = AbiturBWFixture.f1()
        let profile = AbiturBWProfile()
        var workspace = profile.makeWorkspace(trackingStartedAt: Date(timeIntervalSince1970: 1_800_000_000))
        workspace.subjects = f.subjects.map { Subject(id: $0.id, name: $0.catalogKey ?? "", catalogKey: $0.catalogKey) }
        let notTaken = Subject(name: "Not taken", catalogKey: K.chemie)   // no courses: left out
        workspace.subjects.append(notTaken)
        for subject in f.subjects {
            for (halfYear, level) in subject.levels {
                workspace.enrollments.append(Enrollment(
                    subjectID: subject.id, termID: workspace.terms[halfYear - 1].id, levelKey: level))
            }
        }
        // An enrollment in an unknown term is left out.
        workspace.enrollments.append(Enrollment(subjectID: notTaken.id, termID: TermID(), levelKey: L.basisfach))
        workspace.profile = profile.storing(AbiturBWState(oralSubjects: f.oralSubjects), in: workspace.profile)

        #expect(try profile.plan(for: workspace) == f.plan)
        #expect(profile.setupIssues(workspace).isEmpty)
    }

    // MARK: F3, edge cases

    @Test func f3ExactHalfInBlockIRoundsUp() throws {   // V-01
        var f = AbiturBWFixture.f1()
        f.setPoints(K.englisch, 1, 9)
        let outcome = try f.calculate()
        #expect(outcome.blockI.weightedPoints == 453)
        #expect(outcome.blockI.result == 378)   // 377.5
        #expect(outcome.total == 571 && outcome.finalGrade == Rational(12, 5))
    }

    @Test func f3NineCountedCoursesBelowFiveFail() throws {   // R-12
        var f = AbiturBWFixture.f1()
        for halfYear in 1...4 {
            f.setPoints(K.mathematik, halfYear, 4)
            f.setPoints(K.biologie, halfYear, 4)   // needed for the two-sciences rule
        }
        f.setPoints(K.englisch, 1, 4)
        let failing = try f.calculate()
        #expect(failing.check(.underpointCourses)?.value == 9)
        #expect(failing.check(.underpointCourses)?.passed == false)
        #expect(failing.check(.underpointLeistungsfachCourses)?.value == 0)
        #expect(!failing.passed)

        f.setPoints(K.englisch, 1, 5)
        let passing = try f.calculate()
        #expect(passing.check(.underpointCourses)?.value == 8)
        #expect(passing.passed)
    }

    @Test func f3FourLeistungsfachCoursesBelowFiveFail() throws {   // R-12
        var f = AbiturBWFixture.f1()
        for halfYear in 1...4 { f.setPoints(K.sport, halfYear, 4) }
        let failing = try f.calculate()
        #expect(failing.check(.underpointLeistungsfachCourses)?.value == 4)
        #expect(failing.check(.underpointLeistungsfachCourses)?.passed == false)
        #expect(failing.check(.underpointCourses)?.passed == true)
        #expect(failing.selection.doubled == [f[K.deutsch], f[K.physik]])

        f.setPoints(K.sport, 4, 5)
        #expect(try f.calculate().check(.underpointLeistungsfachCourses)?.value == 3)
        #expect(try f.calculate().passed)
    }

    @Test func f3ZeroPointsCountedFails() throws {   // V-06
        var f = AbiturBWFixture.f1()
        f.setPoints(K.mathematik, 1, 0)
        let outcome = try f.calculate()
        #expect(outcome.check(.noZeroCountedCourse)?.value == 1)
        #expect(outcome.check(.noZeroCompulsoryCourse)?.value == 1)
        #expect(!outcome.passed)
    }

    @Test func f3ZeroPointsInAnUncountedCompulsoryCourseFails() throws {   // V-06, V-16
        var f = AbiturBWFixture.f1()
        f.setPoints(K.musik, 4, 0)
        let outcome = try f.calculate()
        #expect(outcome.excluded(from: f.plan).contains(f.course(K.musik, 4)))
        #expect(outcome.check(.noZeroCountedCourse)?.passed == true)
        #expect(outcome.check(.noZeroCompulsoryCourse)?.value == 1)
        #expect(!outcome.passed)
    }

    @Test func f3ZeroPointsInAnUncountedElectiveCoursePasses() throws {   // V-06, V-16
        var f = AbiturBWFixture.f1()
        f.setPoints(K.literaturTheater, 4, 0)
        let outcome = try f.calculate()
        #expect(outcome.excluded(from: f.plan).contains(f.course(K.literaturTheater, 4)))
        #expect(outcome.check(.noZeroCountedCourse)?.passed == true)
        #expect(outcome.check(.noZeroCompulsoryCourse)?.passed == true)
        #expect(outcome.passed && outcome.total == 570)
    }

    @Test func f3BlockIIOf99Fails() throws {   // R-19
        var f = AbiturBWFixture.f1()
        f.exam(K.deutsch, AbiturBWExamParts(written: 5, oralAdditional: 4))   // 56/3 → 19
        f.exam(K.physik, AbiturBWExamParts(written: 5))                       // 20
        f.exam(K.sport, AbiturBWExamParts(written: 5, practical: 5))          // 20
        f.exam(K.mathematik, AbiturBWExamParts(oral: 5))                      // 20
        f.exam(K.geschichte, AbiturBWExamParts(oral: 5))                      // 20
        let failing = try f.calculate()
        #expect(failing.blockII?.result == 99)
        #expect(failing.check(.blockIIMinimum)?.passed == false)
        #expect(failing.checks.filter { !$0.passed }.map(\.id) == [.blockIIMinimum])
        #expect(!failing.passed)

        f.exam(K.deutsch, AbiturBWExamParts(written: 5, oralAdditional: 5))   // 20
        let passing = try f.calculate()
        #expect(passing.blockII?.result == 100 && passing.passed)
    }

    @Test func f3OnlyTwoExamSubjectsWithTwentyFail() {   // R-19
        func result(_ points: Int, _ role: AbiturBWExamRole) -> AbiturBWExamSubjectResult {
            AbiturBWExamSubjectResult(subjectID: SubjectID(), role: role, points: points)
        }
        let two = AbiturBWBlockII.evaluate([result(40, .written), result(40, .written), result(16, .written),
                                            result(16, .oral), result(16, .oral)])
        #expect(two.result == 128)
        #expect(two.check(.strongExamSubjects)?.value == 2)
        #expect(two.failedIDs == [.strongExamSubjects])

        // Three with ≥ 20, but only one of them written.
        let oneWritten = AbiturBWBlockII.evaluate([result(40, .written), result(16, .written), result(16, .written),
                                                   result(28, .oral), result(28, .oral)])
        #expect(oneWritten.failedIDs == [.strongWrittenExamSubjects])

        let enough = AbiturBWBlockII.evaluate([result(40, .written), result(20, .written), result(16, .written),
                                               result(20, .oral), result(4, .oral)])
        #expect(enough.passed)
        let belowFour = AbiturBWBlockII.evaluate([result(40, .written), result(40, .written), result(40, .written),
                                                  result(20, .oral), result(3, .oral)])
        #expect(belowFour.failedIDs == [.examSubjectMinimum])
    }

    @Test func f3WrittenZeroWithAdditionalOralThree() throws {   // R-14, R-19
        var f = AbiturBWFixture.f1()
        f.exam(K.physik, AbiturBWExamParts(written: 0, oralAdditional: 3))
        let passing = try f.calculate()
        #expect(passing.blockII?.subjects.map(\.points) == [41, 4, 40, 28, 40])
        #expect(passing.check(.examSubjectMinimum)?.passed == true)

        f.exam(K.physik, AbiturBWExamParts(written: 0, oralAdditional: 2))
        let failing = try f.calculate()
        #expect(failing.blockII?.subjects.map(\.points) == [41, 3, 40, 28, 40])
        #expect(failing.check(.examSubjectMinimum)?.value == 1)
        #expect(!failing.passed)
    }

    @Test func f3OralSubjectZeroNeedsTwoInTheZusatzpruefung() throws {   // R-19, V-17
        var f = AbiturBWFixture.f1()
        f.exam(K.geschichte, AbiturBWExamParts(oral: 0, oralAdditional: 2))
        #expect(try f.calculate().blockII?.subjects.last?.points == 4)
        f.exam(K.geschichte, AbiturBWExamParts(oral: 0, oralAdditional: 1))
        #expect(try f.calculate().check(.examSubjectMinimum)?.passed == false)
    }

    @Test func f3ForeignLanguageWithKommunikationspruefung() throws {   // R-15, V-02, V-03
        var f = AbiturBWFixture()
        let englisch = f.add(K.englisch, L.leistungsfach, [9, 9, 9, 9])
        let latein = f.add(K.latein, L.leistungsfach, [9, 9, 9, 9])
        let subject = try #require(f.plan.subject(englisch))
        func points(_ parts: AbiturBWExamParts) throws -> Int {
            try AbiturBWBlockII.result(of: subject, as: .written, parts: parts)
        }
        #expect(try points(AbiturBWExamParts(written: 9, kommunikation: 13)) == 40)                      // 3w + k
        #expect(try points(AbiturBWExamParts(written: 9, kommunikation: 13, oralAdditional: 12)) == 43)  // 128/3
        #expect(try points(AbiturBWExamParts(written: 10, kommunikation: 13)) == 43)
        #expect(try points(AbiturBWExamParts(written: 10, kommunikation: 13, oralAdditional: 11)) == 43) // 130/3
        #expect(throws: AbiturBWCalculationError.missingExamParts(englisch, [AbiturBWKeys.Kind.kommunikation])) {
            try points(AbiturBWExamParts(written: 9))
        }
        // Latein is not a modern language: no Kommunikationsprüfung.
        let latin = try #require(f.plan.subject(latein))
        #expect(try AbiturBWBlockII.result(of: latin, as: .written, parts: AbiturBWExamParts(written: 9)) == 36)
    }

    @Test func f3SportAndLuTAsOralSubjectHaveAPracticalPart() throws {   // R-17, V-05
        var f = AbiturBWFixture()
        let sport = f.add(K.sport, L.basisfach, [10, 10, 10, 10])
        let subject = try #require(f.plan.subject(sport))
        #expect(AbiturBWBlockII.requiredParts(of: subject, as: .oral)
                == [AbiturBWKeys.Kind.oral, AbiturBWKeys.Kind.oralPractical])
        #expect(try AbiturBWBlockII.result(of: subject, as: .oral,
                                           parts: AbiturBWExamParts(oral: 10, oralPractical: 11)) == 43)
    }

    // MARK: F3, Besondere Lernleistung (R-11, R-18)

    func withBLL(_ placement: BesondereLernleistung.Placement,
                 courses: [Int] = [12, 13], documentation: Int = 11, colloquium: Int = 14) -> AbiturBWFixture {
        var f = AbiturBWFixture.f3BLL()
        f.bll = BesondereLernleistung(courseResults: courses, documentation: documentation,
                                      colloquium: colloquium, placement: placement)
        return f
    }

    @Test func f3BLLBaseline() throws {
        let outcome = try withBLL(.notCounted).calculate()
        #expect(outcome.bllPlacement == .notCounted)
        #expect(outcome.blockI.weightedPoints == 453 && outcome.blockI.result == 378)
        #expect(outcome.blockII?.result == 189)
        #expect(outcome.total == 567 && outcome.finalGrade == Rational(5, 2))
        #expect(try AbiturBWFixture.f3BLL().calculate().total == 567)
    }

    @Test func f3BLLInBlockI() throws {
        let f = withBLL(.blockI)
        let outcome = try f.calculate()
        #expect(outcome.bllPlacement == .blockI)
        #expect(outcome.selection.includesBLL && outcome.selection.counted.count == 38)
        #expect(outcome.blockI.weightedPoints == 461)   // 2 × 13 for the BLL, two fewer free courses
        #expect(outcome.blockI.result == 384)
        #expect(outcome.total == 573 && outcome.finalGrade == Rational(12, 5))
    }

    @Test func f3BLLInBlockIIReplacesTheOnlyReplaceableOralSubject() throws {
        let f = withBLL(.blockII)
        let outcome = try f.calculate()
        #expect(outcome.bllPlacement == .blockII(replacing: f[K.englisch]))   // not Mathematik (R-18)
        #expect(outcome.blockII?.subjects.map(\.points) == [41, 40, 44, 28, 52])
        #expect(outcome.blockII?.subjects.last?.role == .besondereLernleistung)
        #expect(outcome.blockII?.result == 205)
        #expect(outcome.blockI.result == 378)   // Englisch still counts as the foreign language
        #expect(outcome.total == 583 && outcome.passed)
    }

    @Test func f3BLLAutomaticPicksTheBestPlacement() throws {   // §6.5
        let f = withBLL(.automatic)
        let outcome = try f.calculate()
        #expect(outcome.bllPlacement == .blockII(replacing: f[K.englisch]))
        #expect(outcome.total == 583)
    }

    @Test func f3BLLBelowFiveCountsAsTwoCourses() throws {   // V-14
        let low = try withBLL(.blockI, courses: [4, 4], documentation: 4, colloquium: 4).calculate()
        #expect(low.check(.underpointCourses)?.value == 2)
        let zero = try withBLL(.blockI, courses: [0, 0], documentation: 0, colloquium: 0).calculate()
        #expect(zero.check(.noZeroCountedCourse)?.value == 2)
        #expect(!zero.passed)
    }

    @Test func f3BLLErrors() throws {
        var incomplete = withBLL(.automatic)
        incomplete.bll?.colloquium = nil
        #expect(throws: AbiturBWCalculationError.incompleteBesondereLernleistung) { try incomplete.calculate() }
        incomplete.bll?.placement = .notCounted
        #expect(try incomplete.calculate().bllPlacement == .notCounted)

        // F1: Mathematik can't be replaced, and without Geschichte Aufgabenfeld II is missing.
        var f1 = AbiturBWFixture.f1()
        f1.bll = BesondereLernleistung(courseResults: [12, 13], documentation: 11, colloquium: 14, placement: .blockII)
        #expect(throws: AbiturBWCalculationError.noLegalSelection([.bllCannotReplaceOralSubject])) {
            try f1.calculate()
        }
        #expect(f1.setupIssues().map(\.ruleRefs) == [["R-18"]])
        f1.bll?.placement = .automatic
        #expect(try f1.calculate().bllPlacement == .blockI)   // 452 + 26 − 18 → 383, beats 377
    }

    // MARK: F3, Geographie/Gemeinschaftskunde (R-08, V-09)

    @Test func f3LeistungsfachWirtschaft() throws {
        var f = AbiturBWFixture()
        let all = { (points: Int) -> [Int?] in [points, points, points, points] }
        f.add(K.mathematik, L.leistungsfach, all(10))
        f.add(K.wirtschaft, L.leistungsfach, all(11))
        f.add(K.englisch, L.leistungsfach, all(9))
        f.add(K.deutsch, L.basisfach, all(8))
        f.add(K.geschichte, L.basisfach, all(8))
        f.add(K.gemeinschaftskunde, L.basisfach, [6, nil, nil, 2])
        f.add(K.geographie, L.basisfach, [nil, 3, 9, nil])
        f.add(K.physik, L.basisfach, all(8))
        f.add(K.chemie, L.basisfach, all(8))
        f.add(K.musik, L.basisfach, [7, 7, nil, nil])
        f.add(K.religionEv, L.basisfach, all(12))
        f.add(K.sport, L.basisfach, all(12))
        f.orals(K.deutsch, K.geschichte)
        f.exam(K.mathematik, AbiturBWExamParts(written: 10))
        f.exam(K.wirtschaft, AbiturBWExamParts(written: 11))
        f.exam(K.englisch, AbiturBWExamParts(written: 9, kommunikation: 9))
        f.exam(K.deutsch, AbiturBWExamParts(oral: 8))
        f.exam(K.geschichte, AbiturBWExamParts(oral: 8))

        // Only the first GK course and one Geo course are compulsory (LF28 p.7, p.16).
        let requirement = AbiturBWRules.geoGKRequirement(f.plan)
        #expect(requirement.compulsory == [f.course(K.gemeinschaftskunde, 1)])
        #expect(requirement.oneOf == [f.course(K.geographie, 2), f.course(K.geographie, 3)])

        let outcome = try f.calculate()
        #expect(outcome.selection.counted[f.course(K.gemeinschaftskunde, 1)] == .geographieGemeinschaftskunde)
        #expect(outcome.selection.counted[f.course(K.geographie, 3)] == .geographieGemeinschaftskunde)
        #expect(outcome.excluded(from: f.plan) == [f.course(K.gemeinschaftskunde, 4), f.course(K.geographie, 2)])
        #expect(outcome.passed)
        #expect(f.setupIssues().isEmpty)
    }

    @Test func f1GeoAndGKCoursesAreAllCompulsory() {   // R-08
        let f = AbiturBWFixture.f1()
        let requirement = AbiturBWRules.geoGKRequirement(f.plan)
        #expect(Set(requirement.compulsory) == [f.course(K.geographie, 2), f.course(K.geographie, 3),
                                               f.course(K.gemeinschaftskunde, 1), f.course(K.gemeinschaftskunde, 4)])
        #expect(requirement.oneOf.isEmpty)
    }

    @Test func f2MandatorySetIs32() {   // V-09, R-06, PLAN §6.6
        let f = AbiturBWFixture.f2Structure()
        let requirement = AbiturBWRules.geoGKRequirement(f.plan)
        #expect(requirement.compulsory == [f.course(K.geographie, 1), f.course(K.geographie, 2)])
        let sets = AbiturBWRequirements.mandatorySets(f.plan, oralExamSubjects: f.oralSubjects, points: nil)
        #expect(sets.unmet.isEmpty)
        #expect(sets.options.map(\.count).min() == 32)
        // 12 LF + Mathe 4 + Französisch 4 + Informatik 4 (second science, V-10) + Geschichte 4 + Geo 2
        // + Musik 2
        let smallest = sets.options.first { $0.count == 32 } ?? [:]
        #expect(smallest.filter { $0.value == .secondForeignLanguageOrScience }.keys.allSatisfy { $0.subjectID == f[K.informatik] })
        #expect(smallest.filter { $0.key.subjectID == f[K.musik] }.count == 2)
        #expect(f.setupIssues().isEmpty)
    }

    // MARK: F3, 40-course limit (R-13)

    @Test func f3OralChoicePushingPastFortyCourses() throws {
        var f = AbiturBWFixture()
        let all: [Int?] = [8, 8, 8, 8]
        f.add(K.deutsch, L.leistungsfach, all)
        f.add(K.mathematik, L.leistungsfach, all)
        f.add(K.sport, L.leistungsfach, all)
        f.add(K.englisch, L.basisfach, all)
        f.add(K.physik, L.basisfach, all)
        f.add(K.chemie, L.basisfach, all)
        f.add(K.geschichte, L.basisfach, all)
        f.add(K.gemeinschaftskunde, L.basisfach, [8, nil, nil, 8])
        f.add(K.geographie, L.basisfach, [nil, 8, 8, nil])
        f.add(K.musik, L.basisfach, [8, 8, nil, nil])
        f.add(K.religionEv, L.basisfach, all)
        f.add(K.ethik, L.basisfach, all)
        for key in [K.deutsch, K.mathematik] { f.exam(key, AbiturBWExamParts(written: 8)) }
        f.exam(K.sport, AbiturBWExamParts(written: 8, practical: 8))
        for key in [K.religionEv, K.ethik, K.englisch] { f.exam(key, AbiturBWExamParts(oral: 8)) }

        // 34 compulsory courses + Religion 4 + Ethik 4 = 42.
        f.orals(K.religionEv, K.ethik)
        #expect(f.setupIssues().map(\.ruleRefs) == [["R-06", "R-13"]])
        #expect(f.setupIssues().first?.severity == .error)
        #expect(throws: AbiturBWCalculationError.noLegalSelection([.tooManyMandatoryCourses])) {
            try f.calculate()
        }

        // Englisch already counts: 38.
        f.orals(K.religionEv, K.englisch)
        #expect(f.setupIssues().isEmpty)
        #expect(try f.calculate().passed)
    }

    // MARK: Incomplete Block II and input errors

    @Test func undecidedOralSubjectLeavesBlockIIOpen() throws {
        var f = AbiturBWFixture.f1()
        f.orals(K.mathematik)
        let outcome = try f.calculate()
        #expect(outcome.blockI.result == 377)
        #expect(outcome.blockII == nil && outcome.total == nil && outcome.finalGrade == nil)
        #expect(!outcome.passed)
        #expect(outcome.checks.count == 5)
    }

    @Test func inputErrors() {
        var missing = AbiturBWFixture.f1()
        missing.coursePoints[missing.course(K.biologie, 2)] = nil
        #expect(throws: AbiturBWCalculationError.missingCoursePoints([missing.course(K.biologie, 2)])) {
            try missing.calculate()
        }
        var invalid = AbiturBWFixture.f1()
        invalid.setPoints(K.biologie, 2, 16)
        #expect(throws: AbiturBWCalculationError.invalidPoints) { try invalid.calculate() }

        var exam = AbiturBWFixture.f1()
        exam.exam(K.sport, AbiturBWExamParts(written: 10))
        #expect(throws: AbiturBWCalculationError.missingExamParts(exam[K.sport], [AbiturBWKeys.Kind.practical])) {
            try exam.calculate()
        }
        var twoLF = AbiturBWFixture.f1()
        twoLF.subjects[2].levels = [1: L.basisfach, 2: L.basisfach, 3: L.basisfach, 4: L.basisfach]   // Sport
        #expect(throws: AbiturBWCalculationError.leistungsfaecher) { try twoLF.calculate() }

        var oralLF = AbiturBWFixture.f1()
        oralLF.orals(K.mathematik, K.deutsch)
        #expect(throws: AbiturBWCalculationError.invalidExamSubjects) { try oralLF.calculate() }
    }

    @Test func handMadeSelectionsAreValidated() throws {
        let f = AbiturBWFixture.f1()
        let outcome = try f.calculate()
        var selection = outcome.selection
        #expect(try AbiturBWBlockI.evaluate(selection, plan: f.plan, coursePoints: f.coursePoints) == outcome.blockI)
        selection.doubled = [f[K.deutsch], f[K.mathematik]]
        #expect(throws: AbiturBWCalculationError.invalidSelection) {
            try AbiturBWBlockI.evaluate(selection, plan: f.plan, coursePoints: f.coursePoints)
        }
        selection = outcome.selection
        selection.counted[f.course(K.musik, 3)] = .free
        #expect(throws: AbiturBWCalculationError.invalidSelection) {
            try AbiturBWBlockI.evaluate(selection, plan: f.plan, coursePoints: f.coursePoints)
        }
        // Doubling Sport instead of Deutsch: P = 452 − 41 + 38 = 449 → 374.17.
        selection = outcome.selection
        selection.doubled = [f[K.sport], f[K.physik]]
        let other = try AbiturBWBlockI.evaluate(selection, plan: f.plan, coursePoints: f.coursePoints)
        #expect(other.weightedPoints == 449 && other.result == 374)
    }
}

extension AbiturBWBlockIIResult {
    var failedIDs: [AbiturBWCheck.ID] { checks.filter { !$0.passed }.map(\.id) }
}

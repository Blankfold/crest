import Foundation
import Testing
@testable import SteadyCore

/// The rule constants and formulas of PLAN §6 (R-xx) and their [Verify] defaults (V-xx).
@Suite struct AbiturBWRulesTests {
    typealias Rules = AbiturBWRules
    typealias K = AbiturBWKeys.Subject

    // MARK: R-14, Anlage 2 (F4)

    /// AGVO18 Anlage 2: 4 × (2s + m) / 3 rounded half up, for written result s (rows) and
    /// additional oral result m (columns). Generated independently (Python `fractions`), to be
    /// cross-checked against the printed Anlage 2 (open item in PLAN §13).
    static let anlage2: [[Int]] = [
        /* s= 0 */ [ 0,  1,  3,  4,  5,  7,  8,  9, 11, 12, 13, 15, 16, 17, 19, 20],
        /* s= 1 */ [ 3,  4,  5,  7,  8,  9, 11, 12, 13, 15, 16, 17, 19, 20, 21, 23],
        /* s= 2 */ [ 5,  7,  8,  9, 11, 12, 13, 15, 16, 17, 19, 20, 21, 23, 24, 25],
        /* s= 3 */ [ 8,  9, 11, 12, 13, 15, 16, 17, 19, 20, 21, 23, 24, 25, 27, 28],
        /* s= 4 */ [11, 12, 13, 15, 16, 17, 19, 20, 21, 23, 24, 25, 27, 28, 29, 31],
        /* s= 5 */ [13, 15, 16, 17, 19, 20, 21, 23, 24, 25, 27, 28, 29, 31, 32, 33],
        /* s= 6 */ [16, 17, 19, 20, 21, 23, 24, 25, 27, 28, 29, 31, 32, 33, 35, 36],
        /* s= 7 */ [19, 20, 21, 23, 24, 25, 27, 28, 29, 31, 32, 33, 35, 36, 37, 39],
        /* s= 8 */ [21, 23, 24, 25, 27, 28, 29, 31, 32, 33, 35, 36, 37, 39, 40, 41],
        /* s= 9 */ [24, 25, 27, 28, 29, 31, 32, 33, 35, 36, 37, 39, 40, 41, 43, 44],
        /* s=10 */ [27, 28, 29, 31, 32, 33, 35, 36, 37, 39, 40, 41, 43, 44, 45, 47],
        /* s=11 */ [29, 31, 32, 33, 35, 36, 37, 39, 40, 41, 43, 44, 45, 47, 48, 49],
        /* s=12 */ [32, 33, 35, 36, 37, 39, 40, 41, 43, 44, 45, 47, 48, 49, 51, 52],
        /* s=13 */ [35, 36, 37, 39, 40, 41, 43, 44, 45, 47, 48, 49, 51, 52, 53, 55],
        /* s=14 */ [37, 39, 40, 41, 43, 44, 45, 47, 48, 49, 51, 52, 53, 55, 56, 57],
        /* s=15 */ [40, 41, 43, 44, 45, 47, 48, 49, 51, 52, 53, 55, 56, 57, 59, 60],
    ]

    @Test func anlage2AllCells() {
        var cells = 0
        for s in 0...15 {
            for m in 0...15 {
                #expect(Rules.writtenExamSubjectResult(written: Rational(s), additionalOral: m)
                        == Self.anlage2[s][m], "s=\(s) m=\(m)")
                cells += 1
            }
        }
        #expect(cells == 256)
    }

    @Test func r14ExamplesFromThePlan() {
        #expect(Rules.writtenExamSubjectResult(written: 10, additionalOral: 11) == 41)   // 41.33
        // 4 · 32 / 3 = 42.67 → 43 (e.g. s = 11, m = 10)
        #expect(Rules.writtenExamSubjectResult(written: 11, additionalOral: 10) == 43)
        #expect(Rules.writtenExamSubjectResult(written: 11, additionalOral: nil) == 44)
        #expect(Rules.oralExamSubjectResult(oral: 7) == 28)
    }

    // MARK: R-21, Anlage 3 (F4)

    @Test func anlage3MatchesTheFormula() {
        for total in 300...900 {
            // For 300…822: ⌊(17/3 − E/180) × 10⌋ / 10 = ⌊(1020 − E) / 18⌋ tenths.
            let tenths = total >= 823 ? 10 : (1020 - total) / 18
            #expect(Rules.finalGrade(totalPoints: total) == Rational(tenths, 10), "E = \(total)")
        }
        #expect(Rules.finalGrade(totalPoints: 299) == nil)
        #expect(Rules.finalGrade(totalPoints: 901) == nil)
    }

    @Test func anlage3Boundaries() {
        func grade(_ total: Int) -> Rational? { Rules.finalGrade(totalPoints: total) }
        #expect(grade(900) == 1 && grade(823) == 1)
        #expect(grade(822) == Rational(11, 10) && grade(805) == Rational(11, 10))
        #expect(grade(804) == Rational(12, 10))
        #expect(grade(570) == Rational(5, 2))     // F1
        #expect(grade(318) == Rational(39, 10) && grade(301) == Rational(39, 10))
        #expect(grade(300) == 4)
        #expect(Rules.finalGradeTable.count == 31)
        #expect(zip(Rules.finalGradeTable, Rules.finalGradeTable.dropFirst()).allSatisfy {
            $0.minimumPoints > $1.minimumPoints && $1.gradeTenths == $0.gradeTenths + 1
        })
    }

    // MARK: Block I (R-06…R-12)

    @Test func blockIConstants() {
        #expect(Rules.countedCourseCount == 40)
        #expect(Rules.blockIWeightedCourseCount == 48)                       // R-09: 40 + 2 × 4
        #expect(Rules.blockIResult(weightedPoints: 48 * 15) == Rules.blockIMaximum)
        #expect(Rules.blockIMinimum == 200 && Rules.maxUnderpointCourses == 8
                && Rules.maxUnderpointLeistungsfachCourses == 3 && Rules.underpointBelow == 5)
        #expect(Rules.bllCourseCount == 2)
    }

    @Test func v01BlockIRoundsHalfUp() {   // R-10, V-01, F3
        #expect(Rules.blockIResult(weightedPoints: 453) == 378)   // 377.5
        #expect(Rules.blockIResult(weightedPoints: 447) == 373)   // 372.5
        #expect(Rules.blockIResult(weightedPoints: 452) == 377)   // 376.67
        #expect(Rules.blockIResult(weightedPoints: 454) == 378)   // 378.33
        #expect(Rules.blockIResult(weightedPoints: 0) == 0)
    }

    @Test func v11BLLGesamtnote() {   // R-11, V-11
        func note(_ courses: [Int], _ documentation: Int?, _ colloquium: Int?) -> Int? {
            Rules.bllGesamtnote(BesondereLernleistung(
                courseResults: courses, documentation: documentation, colloquium: colloquium))
        }
        #expect(note([12, 13], 11, 14) == 13)   // 50 / 4 = 12.5 → 13
        #expect(note([12, 12], 12, 12) == 12)
        #expect(note([10, 11], 10, 10) == 10)   // 41 / 4 = 10.25
        #expect(note([10, 11], 11, 11) == 11)   // 43 / 4 = 10.75
        #expect(note([15, 15], 15, 15) == 15)
        #expect(note([12], 11, 14) == nil)      // incomplete
        #expect(note([12, 13], nil, 14) == nil)
        #expect(note([12, 16], 11, 14) == nil)  // invalid
    }

    @Test func verifyDefaultsForBlockI() {
        #expect(Rules.zeroFailsWhenCounted && Rules.zeroFailsWhenCompulsory)     // V-06
        #expect(Rules.bllCountsAsUnderpointCourses == 2)                         // V-14
        #expect(!Rules.lateForeignLanguagesCountForTwoLanguages)                 // V-15
    }

    // MARK: Block II (R-13…R-19)

    @Test func v02v03ForeignLanguageWrittenResult() {   // R-15
        #expect(Rules.foreignLanguageWrittenWeight == 3 && Rules.kommunikationWeight == 1)
        #expect(Rules.foreignLanguageWrittenResult(written: 9, kommunikation: 13) == 10)
        // Not rounded: (30 + 13) / 4 = 43/4; written-only then gives exactly 3w + k.
        let s = Rules.foreignLanguageWrittenResult(written: 10, kommunikation: 13)
        #expect(s == Rational(43, 4))
        #expect(Rules.writtenExamSubjectResult(written: s, additionalOral: nil) == 43)
        // With an additional oral exam: 4 · (2 · 43/4 + 11) / 3 = 130/3 → 43.
        #expect(Rules.writtenExamSubjectResult(written: s, additionalOral: 11) == 43)
        for w in 0...15 {
            for k in 0...15 {
                let result = Rules.foreignLanguageWrittenResult(written: w, kommunikation: k)
                #expect(Rules.writtenExamSubjectResult(written: result, additionalOral: nil) == 3 * w + k)
            }
        }
    }

    @Test func v04WrittenPracticalResult() {   // R-16
        #expect(Rules.writtenPracticalResult(written: 9, practical: 12) == Rational(21, 2))
        for w in 0...15 {
            for p in 0...15 {
                let s = Rules.writtenPracticalResult(written: w, practical: p)
                #expect(Rules.writtenExamSubjectResult(written: s, additionalOral: nil) == 2 * (w + p))
            }
        }
        // With an additional oral exam: 4 · (21 + 10) / 3 = 124/3 → 41.
        #expect(Rules.writtenExamSubjectResult(written: Rational(21, 2)!, additionalOral: 10) == 41)
    }

    @Test func v05OralPracticalResult() {   // R-17
        #expect(Rules.oralPartWeight == 1 && Rules.practicalPartWeight == 2)
        let m = Rules.oralPracticalResult(oral: 10, practical: 11)
        #expect(m == Rational(32, 3))                              // not rounded
        #expect(Rules.oralExamSubjectResult(oral: m) == 43)       // 128/3 = 42.67
        #expect(Rules.oralExamSubjectResult(oral: Rules.oralPracticalResult(oral: 9, practical: 10)) == 39)  // 116/3 = 38.67
    }

    @Test func v17OralWithAdditionalExam() {
        // R-19 note: oral 0 needs ≥ 2 in the Zusatzprüfung to reach 4.
        #expect(Rules.oralExamSubjectResult(oral: Rules.oralWithAdditionalResult(oral: 0, additional: 2)) == 4)
        #expect(Rules.oralExamSubjectResult(oral: Rules.oralWithAdditionalResult(oral: 0, additional: 1)) == 2)
        #expect(Rules.oralExamSubjectResult(oral: Rules.oralWithAdditionalResult(oral: 7, additional: 8)) == 30)
    }

    @Test func r19WrittenZeroNeedsThreeInTheAdditionalOral() {
        #expect(Rules.writtenExamSubjectResult(written: 0, additionalOral: 3) == 4)
        #expect(Rules.writtenExamSubjectResult(written: 0, additionalOral: 2) == 3)
        #expect(Rules.writtenExamSubjectResult(written: 0, additionalOral: nil) == 0)
    }

    @Test func blockIIConstants() {   // R-13, R-14, R-19, V-08
        #expect(Rules.examSubjectCount == 5 && Rules.oralExamSubjectCount == 2 && Rules.examSubjectWeight == 4)
        #expect(Rules.blockIIMaximum == 300 && Rules.blockIIMinimum == 100)
        #expect(Rules.strongExamSubjectPoints == 20 && Rules.strongExamSubjectCount == 3
                && Rules.strongWrittenExamSubjectCount == 2 && Rules.examSubjectMinimumPoints == 4)
        #expect(Rules.bllCountsAsExamSubject)
        #expect(Rules.modernForeignLanguages == [K.englisch, K.franzoesisch, K.spanisch, K.italienisch, K.russisch])
    }

    @Test func oralSubjectEligibility() {   // R-13
        typealias L = AbiturBWKeys.Level
        func subject(_ key: String, _ level: String, halfYears: [Int] = [1, 2, 3, 4]) -> AbiturBWPlan.Subject {
            AbiturBWPlan.Subject(
                catalogKey: key, tags: AbiturBWProfile().catalogEntry(key)?.tags ?? [],
                levels: Dictionary(uniqueKeysWithValues: halfYears.map { ($0, level) }))
        }
        #expect(Rules.isEligibleOralSubject(subject(K.religionEv, L.basisfach)))
        #expect(Rules.isEligibleOralSubject(subject(K.sport, L.basisfach)))
        #expect(!Rules.isEligibleOralSubject(subject(K.deutsch, L.leistungsfach)))
        #expect(Rules.isEligibleOralSubject(subject(K.vkMathematik, L.wahlbereich)))
        #expect(Rules.isEligibleOralSubject(subject(K.literaturTheater, L.wahlbereich)))
        #expect(Rules.isEligibleOralSubject(subject(K.spanischSpaet, L.wahlbereich)))
        #expect(!Rules.isEligibleOralSubject(subject(K.darstellendeGeometrie, L.wahlbereich, halfYears: [3, 4])))
        #expect(!Rules.isEligibleOralSubject(subject(K.seminarkurs, L.wahlbereich)))
        #expect(!Rules.isEligibleOralSubject(AbiturBWPlan.Subject(catalogKey: nil, tags: [], levels: [1: L.basisfach])))
    }
}

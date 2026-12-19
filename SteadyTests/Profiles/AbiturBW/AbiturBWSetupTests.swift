import Foundation
import Testing
@testable import SteadyCore

/// Setup checks (R-04, R-13, R-06, R-18, V-07).
@Suite struct AbiturBWSetupTests {
    typealias K = AbiturBWKeys.Subject
    typealias L = AbiturBWKeys.Level
    let all: [Int?] = [8, 8, 8, 8]

    func keys(_ issues: [SetupIssue]) -> [String] { issues.map(\.message.key) }

    /// F1's courses with other Leistungsfächer or oral subjects.
    func f1(leistungsfaecher: [String] = [K.deutsch, K.physik, K.sport], orals: [String]) -> AbiturBWFixture {
        var f = AbiturBWFixture.f1()
        for index in f.subjects.indices {
            let key = f.subjects[index].catalogKey ?? ""
            let level = leistungsfaecher.contains(key) ? L.leistungsfach
                : key == K.literaturTheater ? L.wahlbereich : L.basisfach
            for halfYear in f.subjects[index].levels.keys { f.subjects[index].levels[halfYear] = level }
        }
        f.oralSubjects = orals.map { f[$0] }
        return f
    }

    // MARK: R-04

    @Test func leistungsfachCountAndHalfYears() {
        let two = f1(leistungsfaecher: [K.deutsch, K.physik], orals: [K.mathematik, K.geschichte])
        #expect(keys(two.setupIssues()) == ["abiturbw.setup.lf.count"])
        #expect(two.setupIssues().first?.severity == .error)
        #expect(two.setupIssues().first?.subjectIDs == [two[K.deutsch], two[K.physik]])

        var partial = AbiturBWFixture.f1()
        partial.subjects[2].levels[4] = L.basisfach   // Sport: Leistungsfach in Hj 1–3 only
        #expect(keys(partial.setupIssues()) == ["abiturbw.setup.lf.halfYears"])
        #expect(partial.setupIssues().first?.subjectIDs == [partial[K.sport]])
    }

    @Test func twoCoreLeistungsfaecherIsOnlyAWarning() {
        // Sport, Musik, Geschichte: no core subject. Deutsch and Mathematik as oral subjects.
        let f = f1(leistungsfaecher: [K.sport, K.musik, K.geschichte], orals: [K.deutsch, K.mathematik])
        let issues = f.setupIssues()
        #expect(issues.first?.message.key == "abiturbw.setup.lf.core")
        #expect(issues.first?.severity == .warning && issues.first?.ruleRefs == ["R-04"])
        // One core subject is not enough either; two are.
        #expect(keys(f1(leistungsfaecher: [K.deutsch, K.musik, K.geschichte], orals: [K.mathematik, K.biologie])
            .setupIssues()).contains("abiturbw.setup.lf.core"))
        #expect(!keys(f1(leistungsfaecher: [K.deutsch, K.biologie, K.geschichte], orals: [K.mathematik, K.englisch])
            .setupIssues()).contains("abiturbw.setup.lf.core"))
    }

    // MARK: R-13

    @Test func oralSubjectsMustBeEligible() {
        #expect(keys(f1(orals: [K.mathematik, K.deutsch]).setupIssues()) == ["abiturbw.setup.oral.leistungsfach"])
        #expect(keys(f1(orals: [K.mathematik, K.geschichte, K.biologie]).setupIssues())
                .first == "abiturbw.setup.oral.tooMany")

        var gk = f1(orals: [K.mathematik, K.gemeinschaftskunde])   // GK only in Hj 1 and 4
        #expect(keys(gk.setupIssues()) == ["abiturbw.setup.oral.geoGKHalfYears"])
        gk.oralSubjects = [gk[K.mathematik], SubjectID()]   // not taken at all
        #expect(keys(gk.setupIssues()) == ["abiturbw.setup.oral.notEligible"])

        var seminar = AbiturBWFixture.f1()
        let seminarkurs = seminar.add(K.seminarkurs, L.wahlbereich, [12, 12, nil, nil])
        seminar.oralSubjects = [seminar[K.mathematik], seminarkurs]
        #expect(keys(seminar.setupIssues()) == ["abiturbw.setup.oral.notEligible"])
        // LuT (Wahlbereich) may be an oral subject; here it only leaves Aufgabenfeld II uncovered.
        #expect(keys(f1(orals: [K.mathematik, K.literaturTheater]).setupIssues())
                == ["abiturbw.setup.exam.aufgabenfelder"])
    }

    @Test func missingOralSubjectsAreAWarningUntilTheyCanNoLongerFit() {
        let none = f1(orals: [])
        #expect(keys(none.setupIssues()) == ["abiturbw.setup.oral.missing"])
        #expect(none.setupIssues().first?.severity == .warning)

        // Deutsch is a Leistungsfach; Mathematik still needs a slot: fine with one slot open.
        #expect(keys(f1(orals: [K.geschichte]).setupIssues()) == ["abiturbw.setup.oral.missing"])
        // With Biologie chosen, the last slot can't hold both Mathematik and Aufgabenfeld II.
        #expect(keys(f1(orals: [K.biologie]).setupIssues())
                == ["abiturbw.setup.oral.missing", "abiturbw.setup.exam.aufgabenfelder"])
    }

    @Test func deutschAndMathematikMustBeExamSubjects() {
        // Neither is a Leistungsfach and one oral slot is taken by Religion.
        let f = f1(leistungsfaecher: [K.physik, K.englisch, K.geschichte], orals: [K.religionEv])
        #expect(keys(f.setupIssues()).contains("abiturbw.setup.exam.deutschMathematik"))
        let fine = f1(leistungsfaecher: [K.physik, K.englisch, K.geschichte], orals: [K.deutsch, K.mathematik])
        #expect(fine.setupIssues().isEmpty)
    }

    @Test func allThreeAufgabenfelderMustBeCovered() {
        // Deutsch (I), Physik (III), Sport (none), Mathematik (III), Englisch (I): no II.
        let f = f1(orals: [K.mathematik, K.englisch])
        #expect(keys(f.setupIssues()) == ["abiturbw.setup.exam.aufgabenfelder"])
        #expect(f.setupIssues().first?.ruleRefs == ["R-13"])
    }

    // MARK: R-06

    @Test func blockIRequirementsAreReported() {
        var f = AbiturBWFixture.f1()
        f.subjects.removeAll { $0.catalogKey == K.musik }
        f.subjects[f.subjects.firstIndex { $0.catalogKey == K.biologie } ?? 0].levels[4] = nil
        let issues = f.setupIssues()
        #expect(keys(issues) == ["abiturbw.setup.blockI.secondForeignLanguageOrScience",
                                 "abiturbw.setup.blockI.kunstMusik"])
        #expect(issues.allSatisfy { $0.severity == .error && $0.ruleRefs == ["R-06"] })
    }

    @Test func fewerThanFortyCourses() {
        var f = AbiturBWFixture.f1()
        f.subjects.removeAll { $0.catalogKey == K.religionEv || $0.catalogKey == K.literaturTheater }   // 36 left
        #expect(keys(f.setupIssues()) == ["abiturbw.setup.blockI.notEnoughCourses"])
        #expect(throws: AbiturBWCalculationError.noLegalSelection([.notEnoughCourses])) { try f.calculate() }
    }

    // MARK: V-07

    @Test func max2CoursesSubjects() {
        var f = AbiturBWFixture.f1()
        f.add(K.darstellendeGeometrie, L.wahlbereich, [8, 8, 8, nil])
        #expect(keys(f.setupIssues()) == ["abiturbw.setup.max2courses"])
        #expect(f.setupIssues().first?.severity == .warning && f.setupIssues().first?.ruleRefs == ["V-07"])
    }

    // MARK: Strings

    /// Every key the profile's sources name is in the string catalog, in English and German.
    @Test func everyProfileStringIsInTheCatalog() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let catalogData = try Data(contentsOf: root.appending(path: "Steady/Resources/Localizable.xcstrings"))
        let catalog = try #require(try JSONSerialization.jsonObject(with: catalogData) as? [String: Any])
        let strings = try #require(catalog["strings"] as? [String: Any])

        let folder = root.appending(path: "SteadyCore/Profiles/AbiturBW")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        let pattern = try Regex(#"LocalizedStringResource\(\s*"(abiturbw\.[A-Za-z0-9.\-]+)""#)
        var keys = Set<String>()
        for file in files where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            for match in source.matches(of: pattern) {
                if let key = match.output[1].substring { keys.insert(String(key)) }
            }
        }
        #expect(keys.count > 80)
        #expect(keys.contains("abiturbw.setup.exam.over40"))
        #expect(keys.contains("abiturbw.check.examMinimum"))
        for key in keys.sorted() {
            let entry = strings[key] as? [String: Any]
            let localizations = entry?["localizations"] as? [String: Any]
            var specifiers: [String: Int] = [:]
            for language in ["en", "de"] {
                let unit = (localizations?[language] as? [String: Any])?["stringUnit"] as? [String: Any]
                let value = unit?["value"] as? String ?? ""
                #expect(!value.isEmpty, "\(key) has no \(language) string")
                specifiers[language] = value.matches(of: /%lld/).count
            }
            // Interpolated figures (report checks) must appear in both languages.
            #expect(specifiers["en"] == specifiers["de"], "\(key): en and de differ in format specifiers")
        }
    }
}

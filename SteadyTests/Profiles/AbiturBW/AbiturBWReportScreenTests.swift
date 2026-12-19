import Foundation
import Testing
@testable import SteadyCore

/// The Abitur report as the screen shows it (PLAN §7.3, M9): F1 entered by hand against the
/// Zeugnis Muster, F2 as a projection with its markers, why each course counts (D-05), and the
/// inline assumptions (D-04) with undo.
@Suite struct AbiturBWReportScreenTests {
    typealias F = AbiturBWWorkspaceFixture
    typealias K = AbiturBWKeys.Subject
    typealias Kind = AbiturBWKeys.Kind
    typealias Mark = ReportPresentation.Mark

    let de = Locale(identifier: "de_DE")
    let calendar = Calendar.gregorian("Europe/Berlin")

    func screen(_ f: F, _ policy: ProjectionPolicy = .projectMissing) throws -> ReportPresentation {
        ReportPresentation(try #require(f.report(policy)), scale: f.profile.scale, locale: de)
    }

    func screen(_ workspace: Workspace) throws -> ReportPresentation {
        let profile = AbiturBWProfile()
        let report = try #require(profile.qualification(workspace, projection: .projectMissing, calendar: calendar))
        return ReportPresentation(report, scale: profile.scale, locale: de)
    }

    // MARK: F1, Zeugnis Muster (LF28 p.52)

    @Test func f1MatchesTheZeugnisMuster() throws {
        let f = F.f1()
        let p = try screen(f)
        #expect(p.headline.value == .init(text: "2,5", state: .official))
        #expect(p.keyFigures.map(\.value.text) == ["377", "193", "570"])
        #expect(p.keyFigures.map(\.outOf) == ["600", "300", "900"])
        #expect(p.checkCounts == .init(passed: 9, failed: 0, open: 0))
        #expect(p.provenance.kind == .official)

        let blockI = try #require(p.section(AbiturBWReport.blockISectionID))
        #expect(blockI.totals.map(\.value.text) == ["452", "377"])
        #expect(texts(blockI, f[K.deutsch]) == ["11", "9", "11", "10"])
        #expect(marks(blockI, f[K.deutsch]) == [.countedTwice, .countedTwice, .countedTwice, .countedTwice])
        #expect(marks(blockI, f[K.physik]) == [.countedTwice, .countedTwice, .countedTwice, .countedTwice])
        #expect(marks(blockI, f[K.sport]) == [.counted, .counted, .counted, .counted])
        #expect(texts(blockI, f[K.musik]) == ["8", "9", "7", "7"])
        #expect(marks(blockI, f[K.musik]) == [.counted, .counted, .notCounted, .notCounted])
        #expect(texts(blockI, f[K.gemeinschaftskunde]) == ["9", nil, nil, "5"])
        #expect(blockI.row(f[K.gemeinschaftskunde])?.cells.map { $0 == nil } == [false, true, true, false])
        #expect(texts(blockI, f[K.geographie]) == [nil, "8", "6", nil])
        // 40 counted courses, 12 of them advanced.
        let counted = blockI.rows.flatMap(\.cells).compactMap { $0?.value.mark }.filter { $0 != .notCounted }
        #expect(counted.count == 40)
        #expect(counted.filter { $0 == .countedTwice }.count == 8)

        let blockII = try #require(p.section(AbiturBWReport.blockIISectionID))
        #expect(blockII.columns.map(\.key) == [
            "abiturbw.report.part.written", "abiturbw.report.part.practical", "abiturbw.report.part.oral",
            "abiturbw.report.part.oral.additional", "abiturbw.report.part.result",
        ])
        #expect(blockII.rows.map { $0.cells.last??.value.text } == ["41", "44", "40", "28", "40"])
        #expect(blockII.rows.allSatisfy { $0.cells.last??.value.mark == .counted })
        // Everything is an official grade or result: nothing to assume.
        #expect(p.sections.allSatisfy { $0.rows.allSatisfy { $0.cells.allSatisfy { $0?.assumption == nil } } })
    }

    @Test func f1ExplainsWhyEachCourseCounts() throws {
        let f = F.f1()
        let blockI = try #require(try screen(f).section(AbiturBWReport.blockISectionID))
        let deutsch = try #require(blockI.row(f[K.deutsch])?.cells[0])
        #expect(deutsch.details.map(\.text.key) == ["abiturbw.reason.leistungsfach", "abiturbw.reason.doubled"])
        #expect(deutsch.details.map(\.ruleRefs) == [["R-06"], ["R-09"]])
        let sport = try #require(blockI.row(f[K.sport])?.cells[0])
        #expect(sport.details.map(\.text.key) == ["abiturbw.reason.leistungsfach"])
        let musik = try #require(blockI.row(f[K.musik])?.cells[2])
        #expect(musik.details.map(\.text.key) == ["abiturbw.reason.notCounted"])
        let musikCounted = try #require(blockI.row(f[K.musik])?.cells[0])
        #expect(musikCounted.details.first?.ruleRefs == ["R-06", "R-07"])
        let gk = try #require(blockI.row(f[K.gemeinschaftskunde])?.cells[0])
        #expect(gk.details.map(\.text.key) == ["abiturbw.reason.geoGK"])
        #expect(gk.details.first?.ruleRefs == ["R-06", "R-08", "V-09"])
        let mathe = try #require(blockI.row(f[K.mathematik])?.cells[0])
        #expect(mathe.details.first?.text.key == "abiturbw.reason.mathematik")

        let blockII = try #require(try screen(f).section(AbiturBWReport.blockIISectionID))
        let sportExam = try #require(blockII.row(f[K.sport])?.cells.last ?? nil)
        #expect(sportExam.details.first?.ruleRefs == ["R-14", "R-16", "V-04"])
    }

    @Test func f1MethodShowsItsFigures() throws {
        let p = try screen(F.f1())
        let keys = p.method.map(\.text.key)
        #expect(keys == [
            "abiturbw.method.selection", "abiturbw.method.blockI", "abiturbw.method.blockI.figures",
            "abiturbw.method.blockII", "abiturbw.method.practical", "abiturbw.method.total",
            "abiturbw.method.total.figures", "abiturbw.method.noCompensation", "abiturbw.method.projection",
        ])
        #expect(p.method[1].ruleRefs == ["R-10", "V-01"])
        let figures = p.method.compactMap { note -> String? in
            guard case .localized(let resource) = note.text else { return nil }
            var english = resource
            english.locale = Locale(identifier: "en")
            return String(localized: english)
        }
        #expect(figures.contains("Here: 452 × 40 ÷ 48, rounded, is 377 points."))
        #expect(figures.contains("Here: 377 + 193 = 570 points."))
    }

    @Test func f1WithoutExamsLeavesBlockIIOpenOrProjectsIt() throws {
        let f = F.f1(exams: false)
        // Known values only: Block I is final, Block II and the total stay open.
        let known = try screen(f, .knownValuesOnly)
        #expect(known.headline.value == .init(text: nil, state: nil))
        #expect(known.keyFigures.map(\.value.text) == ["377", nil, nil])
        #expect(known.checkCounts == .init(passed: 5, failed: 0, open: 4))
        #expect(!known.method.map(\.text.key).contains("abiturbw.method.total.figures"))

        // Projected: the exam parts come from the subjects' averages and can be assumed.
        let projected = try screen(f)
        #expect(projected.headline.value.state == .projected)
        let blockII = try #require(projected.section(AbiturBWReport.blockIISectionID))
        let parts = blockII.rows.flatMap { $0.cells.dropLast().compactMap { $0 } }
        #expect(!parts.isEmpty)
        #expect(parts.allSatisfy { $0.assumption != nil && $0.value.state == .projected })
        #expect(parts.allSatisfy { $0.details.map(\.text.key) == ["abiturbw.source.average"] })
    }

    // MARK: F2, the projection

    @Test func f2OpenShowsEstimatesProjectionsAndNoBasis() throws {
        let f = F.f2()
        let p = try screen(f)
        #expect(p.headline.value.text == nil)
        #expect(p.provenance == Provenance(estimateCount: 3, projectedCount: 12, missingCount: 34))
        #expect(p.checkCounts == .init(passed: 0, failed: 0, open: 9))

        let blockI = try #require(p.section(AbiturBWReport.blockISectionID))
        let deutsch = try #require(blockI.row(f[K.deutsch]))
        #expect(deutsch.cells.map { $0?.value } == [
            .init(text: "13,0", state: .estimate), .init(text: "13", state: .projected),
            .init(text: "13", state: .projected), .init(text: "13", state: .projected),
        ])
        #expect(deutsch.cells[0]?.assumption == nil)   // graded work: an override wouldn't count
        #expect(deutsch.cells[0]?.details.map(\.text.key) == ["abiturbw.source.estimate"])
        #expect(deutsch.cells[1]?.assumption == ReportAssumption(
            key: AbiturBWAssumption.course(f.courseKey(K.deutsch, 2)).key, value: nil))
        #expect(deutsch.cells[1]?.details.map(\.text.key) == ["abiturbw.source.average"])

        let mathe = try #require(blockI.row(f[K.mathematik])?.cells[0])
        #expect(mathe.value == .init(text: nil, state: nil))   // never 0
        #expect(mathe.details.map(\.text.key) == ["abiturbw.source.missing"])
        #expect(mathe.assumption?.value == nil)

        let blockII = try #require(p.section(AbiturBWReport.blockIISectionID))
        let written = try #require(blockII.row(f[K.deutsch])?.cells[0])
        #expect(written.value == .init(text: "13", state: .projected))
        #expect(written.assumption?.key == AbiturBWAssumption.examPart(f[K.deutsch], kind: Kind.written).key)
        let oral = try #require(blockII.row(f[K.mathematik])?.cells.compactMap { $0 }.first)
        #expect(oral.value == .init(text: nil, state: nil))
        #expect(oral.assumption?.key == AbiturBWAssumption.examPart(f[K.mathematik], kind: Kind.oral).key)
    }

    @Test func f2CompleteMarksTheChoice() throws {
        let f = F.f2Complete()
        let p = try screen(f)
        #expect(p.headline.value == .init(text: "2,2", state: .projected))
        #expect(p.keyFigures.map(\.value.text) == ["423", "200", "623"])
        let blockI = try #require(p.section(AbiturBWReport.blockISectionID))
        #expect(marks(blockI, f[K.deutsch]).allSatisfy { $0 == .countedTwice })
        #expect(marks(blockI, f[K.chemie]).allSatisfy { $0 == .countedTwice })
        #expect(marks(blockI, f[K.gemeinschaftskunde]).allSatisfy { $0 == .counted })
        #expect(marks(blockI, f[K.religionEv]) == [.counted, .counted, .notCounted, .notCounted])
        #expect(marks(blockI, f[K.musik]) == [.counted, .counted, .notCounted, .notCounted])
        let astronomy = try #require(blockI.row(f[K.astronomie])?.cells[2])
        #expect(astronomy.value.text == "12")
        #expect(astronomy.value.state == .projected)
        #expect(astronomy.assumption?.value == .integer(12))
        #expect(astronomy.details.first?.text.key == "abiturbw.source.assumption")
    }

    @Test func knownValuesOnlyOffersNoAssumptions() throws {
        let p = try screen(F.f2(), .knownValuesOnly)
        #expect(p.sections.allSatisfy { $0.rows.allSatisfy { $0.cells.allSatisfy { $0?.assumption == nil } } })
    }

    // MARK: Inline assumptions (D-04)

    @Test func aCourseAssumptionCanBeSetAndUndone() throws {
        let f = F.f2Complete()
        let original = f.current
        let profile = AbiturBWProfile()
        let key = AbiturBWAssumption.course(f.courseKey(K.mathematik, 2)).key
        let before = try screen(original)
        // Four Mathe courses are compulsory, so it counts either way.
        #expect(cell(before, f[K.mathematik], 1)?.value == .init(text: "9", state: .projected, mark: .counted))

        let edit = try #require(original.editSettingAssumption(.integer(13), for: key, profile: profile))
        #expect(edit == .assumption(key: key, before: nil, after: .integer(13)))
        var workspace = original
        workspace.apply(edit)
        #expect(try profile.state(of: workspace.profile).projectionOverrides[f.courseKey(K.mathematik, 2)] == 13)
        #expect(profile.assumption(for: key, in: workspace.profile) == .integer(13))
        let after = try screen(workspace)
        let mathe = try #require(cell(after, f[K.mathematik], 1))
        #expect(mathe.value == .init(text: "13", state: .projected, mark: .counted))
        #expect(mathe.assumption?.value == .integer(13))
        #expect(mathe.details.first?.text.key == "abiturbw.source.assumption")
        // Only the profile state changed.
        #expect(workspace.assessments == original.assessments)
        #expect(workspace.termResults == original.termResults)

        // Setting the same value again is no edit; undo restores the workspace exactly.
        #expect(workspace.editSettingAssumption(.integer(13), for: key, profile: profile) == nil)
        workspace.apply(edit.inverted)
        #expect(workspace == original)
    }

    @Test func anExamAssumptionCanBeSetAndCleared() throws {
        let f = F.f2Complete()
        let profile = AbiturBWProfile()
        let key = AbiturBWAssumption.examPart(f[K.franzoesisch], kind: Kind.oral).key
        var workspace = f.current
        workspace.apply(try #require(workspace.editSettingAssumption(.integer(14), for: key, profile: profile)))
        #expect(try profile.state(of: workspace.profile).examAssumptions[f[K.franzoesisch]]?.points == [Kind.oral: 14])
        let oral = try #require(try screen(workspace).section(AbiturBWReport.blockIISectionID)?
            .row(f[K.franzoesisch])?.cells.compactMap { $0 }.first)
        #expect(oral.value == .init(text: "14", state: .projected))
        #expect(oral.assumption?.value == .integer(14))

        workspace.apply(try #require(workspace.editSettingAssumption(nil, for: key, profile: profile)))
        // An exam assumption with no parts left is removed.
        #expect(try profile.state(of: workspace.profile).examAssumptions[f[K.franzoesisch]] == nil)
        #expect(workspace == f.current)
    }

    @Test func rejectsWhatIsNotAnAssumption() throws {
        let f = F.f2Complete()
        let profile = AbiturBWProfile()
        let workspace = f.current
        let course = AbiturBWAssumption.course(f.courseKey(K.mathematik, 2)).key
        for value: GradeValue in [.integer(16), .integer(-1), .rational(Rational(19, 2)!), .symbol("A")] {
            #expect(workspace.editSettingAssumption(value, for: course, profile: profile) == nil)
        }
        let id = f[K.mathematik].rawValue.uuidString
        for key in ["", "course:", "course:\(id)", "course:\(id)/nope", "exam:\(id)/\(Kind.klausur)",
                    "exam:nope/\(Kind.oral)", "other:\(id)/\(Kind.oral)"] {
            #expect(AbiturBWAssumption(key: key) == nil, "\(key)")
            #expect(workspace.editSettingAssumption(.integer(10), for: key, profile: profile) == nil, "\(key)")
        }
        // Keys round-trip.
        for assumption in [AbiturBWAssumption.course(f.courseKey(K.religionEv, 3)),
                           .examPart(f[K.chemie], kind: Kind.oralAdditional)] {
            #expect(AbiturBWAssumption(key: assumption.key) == assumption)
        }
    }

    // MARK: Helpers

    func texts(_ section: ReportPresentation.Section, _ subject: SubjectID) -> [String?] {
        section.row(subject)?.cells.map { $0?.value.text } ?? []
    }

    func marks(_ section: ReportPresentation.Section, _ subject: SubjectID) -> [Mark?] {
        section.row(subject)?.cells.map { $0?.value.mark } ?? []
    }

    func cell(_ p: ReportPresentation, _ subject: SubjectID, _ column: Int) -> ReportPresentation.Cell? {
        p.section(AbiturBWReport.blockISectionID)?.row(subject)?.cells[column]
    }
}

extension ReportPresentation {
    func section(_ id: String) -> Section? { sections.first { $0.id == id } }
}

extension ReportPresentation.Section {
    func row(_ id: SubjectID) -> ReportPresentation.Row? { rows.first { $0.id == id.rawValue.uuidString } }
}

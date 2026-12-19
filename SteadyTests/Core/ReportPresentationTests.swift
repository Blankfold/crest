import Foundation
import Testing
@testable import SteadyCore

/// The generic report-to-screen mapping (PLAN §7.3, D-43), with a hand-built report on the
/// test-only profile's scale (grades 1–6): nothing here depends on a shipped profile.
@Suite struct ReportPresentationTests {
    let profile = TestGrades16Profile()
    let de = Locale(identifier: "de_DE")
    let en = Locale(identifier: "en_US")

    func text(_ s: String) -> ReportText { .verbatim(s) }

    /// One grid section (two rows × two terms) and a figures-only section.
    func report() -> QualificationReport {
        let headline = ReportValue(label: text("Average"), amount: .decimal(Rational(5, 2)!, fractionDigits: 1),
                                   state: .projected)
        let grid = ReportSection(
            id: "courses", title: text("Courses"), columns: [text("S1"), text("S2")],
            rows: [
                ReportRow(id: "maths", label: text("Maths"), note: text("×2"), cells: [
                    ReportCell(amount: .grade(.integer(2)), state: .official, counting: .counted, multiplier: 2),
                    ReportCell(amount: .decimal(Rational(47, 20)!, fractionDigits: 1), state: .estimate,
                               counting: .counted,
                               details: [ReportNote(text("why"), ruleRefs: ["X-1"])]),
                ]),
                ReportRow(id: "art", label: text("Art"), cells: [
                    nil,
                    ReportCell(amount: .missing, state: .projected, counting: .notCounted,
                               assumption: ReportAssumption(key: "art/2", value: nil)),
                ]),
            ],
            totals: [
                ReportValue(label: text("Sum"), amount: .points(1234), state: .estimate),
                ReportValue(label: text("Block"), amount: .points(377), state: .estimate, outOf: 600),
            ])
        let figures = ReportSection(
            id: "total", title: text("Total"), columns: [], rows: [],
            totals: [ReportValue(label: text("Total"), amount: .missing, state: .projected, outOf: 900), headline])
        return QualificationReport(
            headline: headline, sections: [grid, figures],
            checks: [
                PassCheck(id: "a", status: .passed, explanation: "a", ruleRefs: ["X-1"]),
                PassCheck(id: "b", status: .failed, explanation: "b", ruleRefs: []),
                PassCheck(id: "c", status: .open, explanation: "c", ruleRefs: []),
                PassCheck(id: "d", status: .open, explanation: "d", ruleRefs: []),
            ],
            provenance: Provenance(estimateCount: 1, projectedCount: 0, missingCount: 1),
            method: [ReportNote(text("step"), ruleRefs: ["X-2"])])
    }

    @Test func formatsNumbersForTheLocale() {
        let german = ReportPresentation(report(), scale: profile.scale, locale: de)
        let english = ReportPresentation(report(), scale: profile.scale, locale: en)
        #expect(german.headline.value == .init(text: "2,5", state: .projected))
        #expect(english.headline.value.text == "2.5")
        // An exact 2.35 rounds half up to 2,4 (never a binary-floating 2,3).
        #expect(german.sections[0].rows[0].cells[1]?.value.text == "2,4")
        // No grouping separators in points.
        #expect(german.sections[0].totals[0].value.text == "1234")
        #expect(german.sections[0].totals[1].outOf == "600")
    }

    @Test func mapsCountingToMarksAndMissingToNoValue() throws {
        let p = ReportPresentation(report(), scale: profile.scale, locale: de)
        let maths = p.sections[0].rows[0]
        #expect(maths.note == text("×2"))
        #expect(maths.cells[0]?.value == .init(text: "2", state: .official, mark: .countedTwice))
        #expect(maths.cells[1]?.value == .init(text: "2,4", state: .estimate, mark: .counted))
        let art = p.sections[0].rows[1]
        #expect(art.cells[0] == nil)   // not taken
        let missing = try #require(art.cells[1])
        // No basis yet: no text and no state, never 0; still marked as not counted.
        #expect(missing.value == .init(text: nil, state: nil, mark: .notCounted))
        #expect(missing.assumption == ReportAssumption(key: "art/2", value: nil))
        #expect(missing.row == text("Art"))
        #expect(missing.column == text("S2"))
        #expect(p.cell(missing.id) == missing)
        #expect(p.cell("nope") == nil)
        #expect(maths.cells[1]?.details == [ReportNote(text("why"), ruleRefs: ["X-1"])])
    }

    @Test func cellIDsAreUnique() {
        let p = ReportPresentation(report(), scale: profile.scale, locale: de)
        let ids = p.sections.flatMap { $0.rows.flatMap { $0.cells.compactMap { $0?.id } } }
        #expect(Set(ids).count == ids.count)
    }

    @Test func keyFiguresAreTheLastFigureWithAMaximumOfEachSection() {
        let p = ReportPresentation(report(), scale: profile.scale, locale: de)
        #expect(p.keyFigures.map(\.label) == [text("Block"), text("Total")])
        #expect(p.keyFigures[1].value == .init(text: nil, state: nil))
        #expect(p.keyFigures[1].outOf == "900")
        #expect(p.sections.map(\.hasGrid) == [true, false])
    }

    @Test func countsChecksAndKeepsProvenanceAndMethod() {
        let p = ReportPresentation(report(), scale: profile.scale, locale: de)
        #expect(p.checkCounts == .init(passed: 1, failed: 1, open: 2))
        #expect(p.checks.map(\.id) == ["a", "b", "c", "d"])
        #expect(p.checks[0].ruleRefs == ["X-1"])
        #expect(p.provenance.kind == .incomplete)
        #expect(p.method == [ReportNote(text("step"), ruleRefs: ["X-2"])])
    }

    @Test func aProfileWithoutAssumptionsAcceptsNone() {
        let workspace = profile.makeWorkspace(trackingStartedAt: Date(timeIntervalSince1970: 0))
        #expect(profile.qualification(workspace, projection: .projectMissing, calendar: .gregorian("Europe/Berlin")) == nil)
        #expect(profile.assumption(for: "anything", in: workspace.profile) == nil)
        #expect(workspace.editSettingAssumption(.integer(2), for: "anything", profile: profile) == nil)
        // Applying one anyway changes nothing.
        var edited = workspace
        edited.apply(.assumption(key: "anything", before: nil, after: .integer(2)),
                     profiles: ProfileRegistry(profiles: [profile]))
        #expect(edited == workspace)
    }

    @Test func anAssumptionEditInverts() {
        let edit = WorkspaceEdit.assumption(key: "k", before: nil, after: .integer(3))
        #expect(edit.inverted == .assumption(key: "k", before: .integer(3), after: nil))
        #expect(edit.inverted.inverted == edit)
    }
}

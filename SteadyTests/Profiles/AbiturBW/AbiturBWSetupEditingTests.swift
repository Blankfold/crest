import Foundation
import Testing
@testable import SteadyCore

/// The setup screen's edits (PLAN §7.1 step 3) and the issues they lead to.
@Suite struct AbiturBWSetupEditingTests {
    typealias Editor = AbiturBWSetupEditor
    typealias K = AbiturBWKeys.Subject
    typealias L = AbiturBWKeys.Level

    let profile = AbiturBWProfile()
    let calendar = Calendar.gregorian("Europe/Berlin")

    private func newSetup() -> Workspace {
        profile.makeSetupWorkspace(trackingStartedAt: calendar.date(2026, 12, 16), calendar: calendar)
    }

    private func id(_ key: String, _ w: Workspace) throws -> SubjectID {
        try #require(w.subjects.first { $0.catalogKey == key }?.id)
    }

    /// F2 (PLAN §6.6), set up the way the screen does it from a new setup.
    private func f2() throws -> Workspace {
        var w = newSetup()
        for key in [K.deutsch, K.chemie, K.gemeinschaftskunde] { Editor.setLeistungsfach(true, key, in: &w) }
        for key in [K.franzoesisch, K.informatik, K.religionEv, K.sport, K.musik] {
            Editor.setHalfYears(Editor.defaultHalfYears(key), of: key, in: &w)
        }
        Editor.setHalfYears([1, 2], of: K.geographie, in: &w)
        Editor.setHalfYears([3, 4], of: K.astronomie, in: &w)
        Editor.setOral(true, try id(K.mathematik, w), in: &w)
        Editor.setOral(true, try id(K.franzoesisch, w), in: &w)
        return w
    }

    private func blocking(_ w: Workspace) -> [String] {
        profile.setupIssues(w).filter(\.blocksSetup).map(\.message.key)
    }

    // MARK: A new setup

    @Test func prefillsHalfYearDates() {
        let terms = newSetup().terms
        let expected = [
            (calendar.date(2026, 8, 1, 12), calendar.date(2027, 1, 31, 12)),
            (calendar.date(2027, 2, 1, 12), calendar.date(2027, 7, 31, 12)),
            (calendar.date(2027, 8, 1, 12), calendar.date(2028, 1, 31, 12)),
            (calendar.date(2028, 2, 1, 12), calendar.date(2028, 7, 31, 12)),
        ]
        #expect(terms.map(\.start) == expected.map(\.0))
        #expect(terms.map(\.end) == expected.map(\.1))
    }

    @Test func preselectsTheCoursesEveryoneTakes() {
        let w = newSetup()
        #expect(w.subjects.compactMap(\.catalogKey)
                == [K.deutsch, K.mathematik, K.geschichte, K.geographie, K.gemeinschaftskunde])
        #expect(Editor.halfYears(of: K.deutsch, in: w) == [1, 2, 3, 4])
        #expect(Editor.halfYears(of: K.gemeinschaftskunde, in: w) == [1, 4])
        #expect(Editor.halfYears(of: K.geographie, in: w) == [2, 3])
    }

    @Test func seminarCourseIsNotOfferedAsACourse() {
        let offered = (Editor.compulsoryAreaSubjects + Editor.electiveSubjects).map(\.key)
        #expect(!offered.contains(K.seminarkurs))
        #expect(offered.count == profile.subjectCatalog.count - 1)
        var w = newSetup()
        Editor.setHalfYears([1, 2], of: K.seminarkurs, in: &w)
        #expect(!w.subjects.contains { $0.catalogKey == K.seminarkurs })
    }

    // MARK: Editing

    @Test func levelFollowsTheAreaOfTheSubject() throws {
        var w = newSetup()
        Editor.setHalfYears([1], of: K.ethik, in: &w)
        Editor.setHalfYears([1], of: K.literaturTheater, in: &w)
        let plan = try profile.plan(for: w)
        #expect(plan.subject(try id(K.ethik, w))?.levels == [1: L.basisfach])
        #expect(plan.subject(try id(K.literaturTheater, w))?.levels == [1: L.wahlbereich])
        // A Wahlbereich subject can't be a Leistungsfach (R-03).
        Editor.setLeistungsfach(true, K.literaturTheater, in: &w)
        #expect(!Editor.isLeistungsfach(K.literaturTheater, in: w))
    }

    @Test func leistungsfachTakesAllHalfYearsAndCanBeUndone() throws {
        var w = newSetup()
        Editor.setLeistungsfach(true, K.geographie, in: &w)
        #expect(Editor.halfYears(of: K.geographie, in: w) == [1, 2, 3, 4])
        #expect(Editor.leistungsfachCount(in: w) == 1)
        Editor.setLeistungsfach(false, K.geographie, in: &w)
        #expect(!Editor.isLeistungsfach(K.geographie, in: w))
        #expect(Editor.halfYears(of: K.geographie, in: w) == [2, 3])
    }

    @Test func aSubjectKeepsItsIdWhenRemovedAndAddedAgain() throws {
        var w = newSetup()
        let german = try id(K.deutsch, w)
        Editor.setHalfYears([], of: K.deutsch, in: &w)
        #expect(Editor.halfYears(of: K.deutsch, in: w).isEmpty)
        Editor.setHalfYears([1, 2], of: K.deutsch, in: &w)
        #expect(try id(K.deutsch, w) == german)
    }

    @Test func oralSubjectsFollowTheCourses() throws {
        var w = try f2()
        let maths = try id(K.mathematik, w)
        let french = try id(K.franzoesisch, w)
        #expect(Editor.state(in: w)?.oralSubjects == [maths, french])
        // A third pick is ignored.
        Editor.setOral(true, try id(K.religionEv, w), in: &w)
        #expect(Editor.state(in: w)?.oralSubjects == [maths, french])
        // Becoming a Leistungsfach or losing every course unpicks it.
        Editor.setLeistungsfach(true, K.mathematik, in: &w)
        #expect(Editor.state(in: w)?.oralSubjects == [french])
        Editor.setHalfYears([], of: K.franzoesisch, in: &w)
        #expect(Editor.state(in: w)?.oralSubjects == [])
    }

    @Test func oralChoicesAreTheEligibleSubjects() throws {
        let w = try f2()
        let choices = Set(Editor.oralChoices(in: w))
        let maths = try id(K.mathematik, w), religion = try id(K.religionEv, w)
        let german = try id(K.deutsch, w), astronomy = try id(K.astronomie, w)
        #expect(choices.isSuperset(of: [maths, religion]))
        #expect(!choices.contains(german), "a Leistungsfach is written")
        #expect(!choices.contains(astronomy))
    }

    // MARK: Issues

    @Test func f2HasNoIssuesAndBuildsTheDocumentedMandatorySet() throws {
        let w = try f2()
        #expect(profile.setupIssues(w) == [])
        let plan = try profile.plan(for: w)
        let sets = AbiturBWRequirements.mandatorySets(plan, oralExamSubjects: plan.oralSubjects, points: nil)
        #expect(sets.options.map(\.count).min() == 32)
    }

    @Test func onlyExamSubjectRuleErrorsBlockContinuing() throws {
        // A new setup has no Leistungsfächer: that blocks.
        var w = newSetup()
        #expect(blocking(w).contains("abiturbw.setup.lf.count"))

        // With three Leistungsfächer, missing Block courses are errors that don't block.
        for key in [K.mathematik, K.physik, K.deutsch] { Editor.setLeistungsfach(true, key, in: &w) }
        let issues = profile.setupIssues(w)
        #expect(issues.contains { $0.severity == .error })
        #expect(blocking(w) == [])
        #expect(issues.filter { $0.severity == .error }.allSatisfy { !$0.ruleRefs.contains("R-13") })

        // Neither Geschichte nor another Aufgabenfeld II oral subject: R-13 blocks.
        Editor.setHalfYears(Set(1...4), of: K.englisch, in: &w)
        Editor.setHalfYears(Set(1...4), of: K.biologie, in: &w)
        Editor.setOral(true, try id(K.englisch, w), in: &w)
        Editor.setOral(true, try id(K.biologie, w), in: &w)
        #expect(blocking(w) == ["abiturbw.setup.exam.aufgabenfelder"])
    }

    // MARK: Applying

    @Test func applyingAFreshSetupOrdersSubjectsAndDropsEmptyOnes() throws {
        var draft = try f2()
        Editor.setHalfYears([], of: K.geschichte, in: &draft)
        var workspace = draft
        profile.applySetup(draft, to: &workspace)
        #expect(Array(workspace.subjects.compactMap(\.catalogKey).prefix(3))
                == [K.deutsch, K.gemeinschaftskunde, K.chemie])
        #expect(!workspace.subjects.contains { $0.catalogKey == K.geschichte })
        #expect(Editor.state(in: workspace)?.oralSubjects.count == 2)
    }

    @Test func applyingAnEditKeepsDataOverridesAndSubjectIds() throws {
        var current = try f2()
        let maths = try id(K.mathematik, current)
        let religion = try id(K.religionEv, current)
        let art = try id(K.musik, current)
        var state = try profile.state(of: current.profile)
        state.projectionOverrides[CourseKey(subjectID: art, termID: current.terms[2].id)] = 12
        current.profile = profile.storing(state, in: current.profile)
        current.assessments = [Assessment(
            subjectID: religion, kindKey: AbiturBWKeys.Kind.klausur, date: calendar.date(2027, 1, 10))]

        var draft = current
        Editor.setHalfYears([], of: K.religionEv, in: &draft)
        Editor.setHalfYears([], of: K.musik, in: &draft)
        Editor.setHalfYears([], of: K.sport, in: &draft)
        Editor.setBesondereLernleistung(BesondereLernleistung(placement: .notCounted), in: &draft)
        profile.applySetup(draft, to: &current)

        #expect(current.assessments.count == 1)
        #expect(current.subjects.first { $0.id == religion }?.isArchived == true)
        #expect(current.subjects.first { $0.id == art }?.isArchived == true)
        #expect(!current.subjects.contains { $0.catalogKey == K.sport })
        #expect(current.subjects.contains { $0.id == maths && !$0.isArchived })
        let after = try profile.state(of: current.profile)
        #expect(after.projectionOverrides == state.projectionOverrides)
        #expect(after.besondereLernleistung?.placement == .notCounted)

        // Adding the archived subject back revives it with the same ID.
        var again = current
        Editor.setHalfYears(Set(1...4), of: K.religionEv, in: &again)
        profile.applySetup(again, to: &current)
        #expect(current.subjects.first { $0.id == religion }?.isArchived == false)
    }

    @Test func aNewSetupSurvivesTheStore() async throws {
        var workspace = try f2()
        profile.applySetup(workspace, to: &workspace)
        try await withTemporaryDirectory { directory in
            let store = Store(directory: directory)
            _ = try await store.load()
            try await store.save(workspace)
            let reopened = Store(directory: directory)
            let result = try await reopened.load()
            #expect(result == .loaded(workspace))
        }
    }
}

import Foundation

private typealias Level = AbiturBWKeys.Level
private typealias Tag = AbiturBWKeys.Tag
private typealias Key = AbiturBWKeys.Subject

/// The edits the setup screen makes on a draft workspace (PLAN §7.1 step 3, Settings ›
/// Profile). Subjects are addressed by catalog key. A subject that loses its last course
/// stays in the draft until `applySetup`, so choosing it again keeps its ID and its data.
public enum AbiturBWSetupEditor {
    /// Catalog subjects the setup doesn't offer as courses. The Seminarkurs is entered only as
    /// the Besondere Lernleistung (owner decision, 2026-12-16), so it can't count twice; §6
    /// doesn't say whether its half-year courses may also count as ordinary courses.
    public static let subjectsNotOfferedAsCourses: Set<String> = [Key.seminarkurs]

    /// Subjects whose courses everyone needs (R-06.2), ticked in a new setup.
    static let preselectedSubjects = [
        Key.deutsch, Key.mathematik, Key.geschichte, Key.geographie, Key.gemeinschaftskunde,
    ]

    private static let catalog = AbiturBWRules.subjectCatalog.filter {
        !subjectsNotOfferedAsCourses.contains($0.key)
    }

    /// The Pflichtbereich (V-13): Leistungsfach or Basisfach (R-03).
    public static let compulsoryAreaSubjects = catalog.filter { $0.tags.contains(Tag.pflicht) }

    /// The Wahlbereich (V-13).
    public static let electiveSubjects = catalog.filter { $0.tags.contains(Tag.wahl) }

    /// The half-years ticked when a subject is added as a whole: all four, except the usual
    /// Geographie / Gemeinschaftskunde split (R-08; schools may differ) and subjects limited to
    /// two courses (V-07).
    public static func defaultHalfYears(_ key: String) -> Set<Int> {
        switch key {
        case Key.gemeinschaftskunde: [1, 4]
        case Key.geographie: [2, 3]
        default:
            template(key)?.tags.contains(Tag.max2Courses) == true
                ? [1, 2] : Set(AbiturBWRules.halfYears)
        }
    }

    // MARK: Courses

    public static func halfYears(of key: String, in workspace: Workspace) -> Set<Int> {
        Set(courses(of: key, in: workspace).map(\.halfYear))
    }

    public static func isLeistungsfach(_ key: String, in workspace: Workspace) -> Bool {
        courses(of: key, in: workspace).contains { $0.levelKey == Level.leistungsfach }
    }

    public static func leistungsfachCount(in workspace: Workspace) -> Int {
        catalog.filter { isLeistungsfach($0.key, in: workspace) }.count
    }

    /// Takes the subject as Basisfach or Wahlbereich course in exactly these half-years; an
    /// empty set removes it.
    public static func setHalfYears(_ halfYears: Set<Int>, of key: String, in workspace: inout Workspace) {
        guard let template = template(key) else { return }
        let level = template.tags.contains(Tag.wahl) ? Level.wahlbereich : Level.basisfach
        enroll(template, level: level, halfYears: halfYears, in: &workspace)
    }

    /// A Leistungsfach is taken in all four half-years (R-04). Unticking it leaves the subject
    /// as an ordinary course. Only Pflichtbereich subjects can be one (R-03).
    public static func setLeistungsfach(_ isOn: Bool, _ key: String, in workspace: inout Workspace) {
        guard let template = template(key), template.tags.contains(Tag.pflicht) else { return }
        if isOn {
            enroll(template, level: Level.leistungsfach, halfYears: Set(AbiturBWRules.halfYears), in: &workspace)
            if let id = subjectID(for: key, in: workspace) { setOral(false, id, in: &workspace) }
        } else if isLeistungsfach(key, in: workspace) {
            setHalfYears(defaultHalfYears(key), of: key, in: &workspace)
        }
    }

    // MARK: Profile state

    public static func state(in workspace: Workspace) -> AbiturBWState? {
        try? AbiturBWProfile().state(of: workspace.profile)
    }

    public static func setCohort(_ cohort: Int, in workspace: inout Workspace) {
        guard AbiturBWRules.supportedCohorts.contains(cohort) else { return }
        modifyState(&workspace) { $0.cohort = cohort }
    }

    /// The subjects the user can pick as oral exam subjects (R-13), plus any already picked
    /// that no longer qualify, so they can be unticked.
    public static func oralChoices(in workspace: Workspace) -> [SubjectID] {
        guard let plan = try? AbiturBWProfile().plan(for: workspace) else { return [] }
        let chosen = Set(plan.oralSubjects)
        return plan.subjects
            .filter { AbiturBWRules.isEligibleOralSubject($0) || chosen.contains($0.id) }
            .map(\.id)
    }

    /// Picks or unpicks an oral exam subject; a third pick is ignored (R-13).
    public static func setOral(_ isOn: Bool, _ id: SubjectID, in workspace: inout Workspace) {
        modifyState(&workspace) { state in
            state.oralSubjects.removeAll { $0 == id }
            if isOn, state.oralSubjects.count < AbiturBWRules.oralExamSubjectCount {
                state.oralSubjects.append(id)
            }
        }
    }

    public static func setBesondereLernleistung(_ bll: BesondereLernleistung?, in workspace: inout Workspace) {
        modifyState(&workspace) { $0.besondereLernleistung = bll }
    }

    // MARK: Term dates

    /// The school-year halves of the Kursstufe for an Abitur year: 1 August to 31 January and
    /// 1 February to 31 July, over the two school years before the exam. A prefill the user can
    /// edit, not a rule.
    static func defaultTermDates(cohort: Int, calendar: Calendar) -> [Int: (start: Date, end: Date)] {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        func day(_ year: Int, _ month: Int, _ day: Int) -> Date? {
            gregorian.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
        }
        var result: [Int: (start: Date, end: Date)] = [:]
        for halfYear in AbiturBWRules.halfYears {
            let schoolYear = cohort - 2 + (halfYear - 1) / 2
            let first = halfYear % 2 == 1
            guard let start = day(first ? schoolYear : schoolYear + 1, first ? 8 : 2, 1),
                let end = day(schoolYear + 1, first ? 1 : 7, 31)
            else { continue }
            result[halfYear] = (start, end)
        }
        return result
    }

    // MARK: Private

    private static func template(_ key: String) -> SubjectTemplate? {
        catalog.first { $0.key == key }
    }

    private static func subjectID(for key: String, in workspace: Workspace) -> SubjectID? {
        workspace.subjects.first { $0.catalogKey == key }?.id
    }

    private static func halfYearTerms(_ workspace: Workspace) -> [TermID: Int] {
        Dictionary(
            workspace.terms.filter { AbiturBWRules.halfYears.contains($0.index) }.map { ($0.id, $0.index) },
            uniquingKeysWith: { first, _ in first })
    }

    private static func courses(of key: String, in workspace: Workspace) -> [(halfYear: Int, levelKey: String)] {
        guard let id = subjectID(for: key, in: workspace) else { return [] }
        let terms = halfYearTerms(workspace)
        return workspace.enrollments.compactMap { enrollment in
            guard enrollment.subjectID == id, let halfYear = terms[enrollment.termID] else { return nil }
            return (halfYear, enrollment.levelKey)
        }
    }

    private static func enroll(
        _ template: SubjectTemplate, level: String, halfYears: Set<Int>, in workspace: inout Workspace
    ) {
        var id = subjectID(for: template.key, in: workspace)
        if id == nil {
            guard !halfYears.isEmpty else { return }
            let subject = Subject(
                name: String(localized: template.name),
                shortName: template.shortName.map { String(localized: $0) },
                catalogKey: template.key)
            workspace.subjects.append(subject)
            id = subject.id
        }
        guard let id else { return }
        let terms = halfYearTerms(workspace)
        workspace.enrollments.removeAll { $0.subjectID == id && terms[$0.termID] != nil }
        for (termID, halfYear) in terms.sorted(by: { $0.value < $1.value }) where halfYears.contains(halfYear) {
            workspace.enrollments.append(Enrollment(subjectID: id, termID: termID, levelKey: level))
        }
        if halfYears.isEmpty { setOral(false, id, in: &workspace) }
    }

    private static func modifyState(_ workspace: inout Workspace, _ change: (inout AbiturBWState) -> Void) {
        guard var state = state(in: workspace) else { return }
        let old = state
        change(&state)
        if state != old {
            workspace.profile = AbiturBWProfile().storing(state, in: workspace.profile)
        }
    }
}

extension AbiturBWProfile {
    /// A new setup: typical half-year dates and the courses everyone takes (R-06.2).
    public func makeSetupWorkspace(trackingStartedAt: Date, calendar: Calendar) -> Workspace {
        var workspace = makeWorkspace(trackingStartedAt: trackingStartedAt)
        let cohort = AbiturBWRules.supportedCohorts.lowerBound
        let dates = AbiturBWSetupEditor.defaultTermDates(cohort: cohort, calendar: calendar)
        for index in workspace.terms.indices {
            let range = dates[workspace.terms[index].index]
            workspace.terms[index].start = range?.start
            workspace.terms[index].end = range?.end
        }
        for key in AbiturBWSetupEditor.preselectedSubjects {
            AbiturBWSetupEditor.setHalfYears(
                AbiturBWSetupEditor.defaultHalfYears(key), of: key, in: &workspace)
        }
        return workspace
    }

    /// Takes over the courses, term dates, Abitur year, oral subjects and BLL from `draft`.
    /// Projection overrides and exam assumptions stay as they are. Subjects end up with the
    /// Leistungsfächer first, then in catalog order.
    public func applySetup(_ draft: Workspace, to workspace: inout Workspace) {
        guard let edited = AbiturBWSetupEditor.state(in: draft),
            var state = AbiturBWSetupEditor.state(in: workspace)
        else { return }
        workspace.adoptSetupFacts(from: draft)
        state.cohort = edited.cohort
        state.oralSubjects = edited.oralSubjects
        state.besondereLernleistung = edited.besondereLernleistung
        workspace.profile = storing(state, in: workspace.profile)
        workspace.removeUnenrolledSubjects(
            keeping: Set(state.projectionOverrides.keys.map(\.subjectID)).union(state.examAssumptions.keys))

        let order = Dictionary(
            uniqueKeysWithValues: AbiturBWRules.subjectCatalog.enumerated().map { ($0.element.key, $0.offset) })
        let advanced = Set(
            workspace.enrollments.filter { $0.levelKey == Level.leistungsfach }.map(\.subjectID))
        func rank(_ subject: Subject) -> (Int, Int) {
            (advanced.contains(subject.id) ? 0 : 1, subject.catalogKey.flatMap { order[$0] } ?? order.count)
        }
        workspace.subjects.sort { rank($0) < rank($1) }
    }
}

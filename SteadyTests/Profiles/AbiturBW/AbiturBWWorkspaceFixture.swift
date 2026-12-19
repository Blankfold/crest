import Foundation
@testable import SteadyCore

/// Builds whole Abitur BW workspaces for projection and report tests: catalog subjects with
/// enrollments, graded work, official half-year grades, exam results and profile state.
struct AbiturBWWorkspaceFixture {
    typealias K = AbiturBWKeys.Subject
    typealias L = AbiturBWKeys.Level
    typealias Kind = AbiturBWKeys.Kind

    let profile = AbiturBWProfile()
    let day0 = Date(timeIntervalSince1970: 1_800_000_000)
    var workspace: Workspace
    var state = AbiturBWState()
    private var ids: [String: SubjectID] = [:]

    init() {
        workspace = profile.makeWorkspace(trackingStartedAt: day0)
    }

    subscript(key: String) -> SubjectID {
        guard let id = ids[key] else { preconditionFailure("No subject \(key) in the fixture") }
        return id
    }

    func term(_ halfYear: Int) -> TermID {
        guard let term = workspace.terms.first(where: { $0.index == halfYear }) else {
            preconditionFailure("No half-year \(halfYear)")
        }
        return term.id
    }

    func course(_ key: String, _ halfYear: Int) -> AbiturBWCourse {
        AbiturBWCourse(self[key], halfYear: halfYear)
    }

    func courseKey(_ key: String, _ halfYear: Int) -> CourseKey {
        CourseKey(subjectID: self[key], termID: term(halfYear))
    }

    /// Adds catalog subject `key` (named like its key) at `level` in `halfYears`.
    @discardableResult
    mutating func add(_ key: String, _ level: String, _ halfYears: [Int] = [1, 2, 3, 4]) -> SubjectID {
        let subject = Subject(name: key, catalogKey: key)
        workspace.subjects.append(subject)
        for halfYear in halfYears {
            workspace.enrollments.append(Enrollment(subjectID: subject.id, termID: term(halfYear), levelKey: level))
        }
        ids[key] = subject.id
        return subject.id
    }

    /// Graded work in a half-year (default: a Klausur).
    mutating func graded(_ key: String, _ halfYear: Int, _ points: Int, kind: String = Kind.klausur,
                         weight: Rational? = nil) {
        workspace.assessments.append(Assessment(
            subjectID: self[key], termID: term(halfYear), kindKey: kind, date: day0, weight: weight,
            grade: .integer(points)))
    }

    /// The official half-year grade.
    mutating func official(_ key: String, _ halfYear: Int, _ points: Int) {
        workspace.termResults.append(TermResult(subjectID: self[key], termID: term(halfYear), grade: .integer(points)))
    }

    /// Official grades for half-years 1… in order; `nil` skips one.
    mutating func official(_ key: String, _ points: [Int?]) {
        for (offset, value) in points.enumerated() {
            if let value { official(key, offset + 1, value) }
        }
    }

    mutating func override(_ key: String, _ halfYear: Int, _ points: Int) {
        state.projectionOverrides[courseKey(key, halfYear)] = points
    }

    /// A graded Abitur exam part, `daysLater` after day 0.
    mutating func examResult(_ key: String, _ kind: String, _ points: Int, daysLater: Int = 0) {
        workspace.assessments.append(Assessment(
            subjectID: self[key], kindKey: kind, date: day0.addingTimeInterval(Double(daysLater) * 86_400),
            grade: .integer(points)))
    }

    mutating func assume(_ key: String, _ kind: String, _ points: Int) {
        state.examAssumptions[self[key], default: ExamAssumption()].points[kind] = points
    }

    mutating func orals(_ keys: String...) {
        state.oralSubjects = keys.map { self[$0] }
    }

    /// The workspace with the state stored in it.
    var current: Workspace {
        var workspace = workspace
        workspace.profile = profile.storing(state, in: workspace.profile)
        return workspace
    }

    func projection(_ policy: ProjectionPolicy = .projectMissing) throws -> AbiturBWProjection {
        try profile.projection(current, policy: policy, calendar: .gregorian("Europe/Berlin"))
    }

    func report(_ policy: ProjectionPolicy = .projectMissing) -> QualificationReport? {
        profile.qualification(current, projection: policy, calendar: .gregorian("Europe/Berlin"))
    }

    // MARK: Fixtures (PLAN §6.6)

    /// F2, an invented setup with only three Hj-1 Klausuren so far: Deutsch 13, GK 8,
    /// Chemie 10.
    static func f2() -> AbiturBWWorkspaceFixture {
        var f = AbiturBWWorkspaceFixture()
        f.add(K.deutsch, L.leistungsfach)
        f.add(K.chemie, L.leistungsfach)
        f.add(K.gemeinschaftskunde, L.leistungsfach)
        f.add(K.mathematik, L.basisfach)
        f.add(K.franzoesisch, L.basisfach)
        f.add(K.informatik, L.basisfach)
        f.add(K.geschichte, L.basisfach)
        f.add(K.geographie, L.basisfach, [1, 2])
        f.add(K.religionEv, L.basisfach)
        f.add(K.sport, L.basisfach)
        f.add(K.musik, L.basisfach)
        f.add(K.astronomie, L.wahlbereich, [3, 4])
        f.orals(K.mathematik, K.franzoesisch)
        f.graded(K.deutsch, 1, 13)
        f.graded(K.gemeinschaftskunde, 1, 8)
        f.graded(K.chemie, 1, 10)
        return f
    }

    /// F2 once every subject has a basis (strict D-04, owner decision 2026-12-16): one Hj-1
    /// Klausur in each other subject, and overrides for Astronomie, which starts in Hj 3.
    static func f2Complete() -> AbiturBWWorkspaceFixture {
        var f = f2()
        for (key, points) in [(K.mathematik, 9), (K.franzoesisch, 10), (K.informatik, 12), (K.geschichte, 8),
                              (K.geographie, 9), (K.religionEv, 11), (K.sport, 13), (K.musik, 10)] {
            f.graded(key, 1, points)
        }
        f.override(K.astronomie, 3, 12)
        f.override(K.astronomie, 4, 12)
        return f
    }

    /// F1, Zeugnis Muster (LF28 p.52), entered as official half-year grades; exam results only
    /// with `exams`.
    static func f1(exams: Bool = true) -> AbiturBWWorkspaceFixture {
        var f = AbiturBWWorkspaceFixture()
        let all = [1, 2, 3, 4]
        for (key, level, points) in [
            (K.deutsch, L.leistungsfach, [11, 9, 11, 10]), (K.physik, L.leistungsfach, [13, 11, 11, 12]),
            (K.sport, L.leistungsfach, [10, 9, 9, 10]), (K.englisch, L.basisfach, [8, 9, 9, 8]),
            (K.musik, L.basisfach, [8, 9, 7, 7]), (K.geschichte, L.basisfach, [11, 9, 10, 12]),
            (K.religionEv, L.basisfach, [9, 9, 10, 10]), (K.mathematik, L.basisfach, [7, 6, 5, 6]),
            (K.biologie, L.basisfach, [9, 10, 7, 9]), (K.literaturTheater, L.wahlbereich, [10, 10, 9, 9]),
        ] as [(String, String, [Int?])] {
            f.add(key, level, all)
            f.official(key, points)
        }
        f.add(K.gemeinschaftskunde, L.basisfach, [1, 4])
        f.official(K.gemeinschaftskunde, [9, nil, nil, 5])
        f.add(K.geographie, L.basisfach, [2, 3])
        f.official(K.geographie, [nil, 8, 6, nil])
        f.orals(K.mathematik, K.geschichte)
        if exams {
            f.examResult(K.deutsch, Kind.written, 10)
            f.examResult(K.deutsch, Kind.oralAdditional, 11)
            f.examResult(K.physik, Kind.written, 11)
            f.examResult(K.sport, Kind.written, 10)
            f.examResult(K.sport, Kind.practical, 10)
            f.examResult(K.mathematik, Kind.oral, 7)
            f.examResult(K.geschichte, Kind.oral, 10)
        }
        return f
    }
}

extension QualificationReport {
    func section(_ id: String) -> ReportSection? { sections.first { $0.id == id } }

    func check(_ id: AbiturBWCheck.ID) -> PassCheck? { checks.first { $0.id == id.rawValue } }

    /// A total of a section by its label key.
    func total(_ sectionID: String, _ labelKey: String) -> ReportValue? {
        section(sectionID)?.totals.first { $0.label.key == labelKey }
    }
}

extension ReportCell {
    /// The cell without its details and assumption (M9), to compare the figures alone.
    var bare: ReportCell { ReportCell(amount: amount, state: state, counting: counting, multiplier: multiplier) }
}

extension ReportSection {
    func row(_ id: SubjectID) -> ReportRow? { rows.first { $0.id == id.rawValue.uuidString } }
}

extension ReportText {
    /// The catalog key of a localized text, the text itself for user data.
    var key: String {
        switch self {
        case .localized(let resource): resource.key
        case .verbatim(let text): text
        }
    }
}

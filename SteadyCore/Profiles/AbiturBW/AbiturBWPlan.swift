import Foundation

private typealias Level = AbiturBWKeys.Level
private typealias Tag = AbiturBWKeys.Tag

/// One course: a subject in one half-year of the Kursstufe (R-03).
public struct AbiturBWCourse: Sendable, Hashable, CustomStringConvertible {
    public var subjectID: SubjectID
    /// 1…4 (`AbiturBWRules.halfYears`).
    public var halfYear: Int

    public init(_ subjectID: SubjectID, halfYear: Int) {
        self.subjectID = subjectID
        self.halfYear = halfYear
    }

    public var description: String { "\(subjectID)/Hj\(halfYear)" }
}

/// The structure of an Abitur BW setup, without any grades: which subjects are taken in which
/// half-years at which level, the oral exam subjects and the Besondere Lernleistung.
///
/// Built from a workspace with `AbiturBWProfile.plan(for:)`, or directly (tests, projection).
public struct AbiturBWPlan: Sendable, Equatable {
    public struct Subject: Sendable, Equatable, Identifiable {
        public var id: SubjectID
        public var catalogKey: String?
        /// The catalog tags (V-13); empty for a subject that isn't in the catalog.
        public var tags: Set<String>
        /// The course level (`AbiturBWKeys.Level`) per half-year the subject is taken in.
        public var levels: [Int: String]

        public init(id: SubjectID = SubjectID(), catalogKey: String?, tags: Set<String>, levels: [Int: String]) {
            self.id = id
            self.catalogKey = catalogKey
            self.tags = tags
            self.levels = levels
        }

        public func has(_ tag: String) -> Bool { tags.contains(tag) }

        /// The half-years the subject is taken in, ascending.
        public var halfYears: [Int] { levels.keys.sorted() }

        /// Its courses, by half-year.
        public var courses: [AbiturBWCourse] { halfYears.map { AbiturBWCourse(id, halfYear: $0) } }

        /// Its courses at one level, by half-year.
        public func courses(at level: String) -> [AbiturBWCourse] {
            halfYears.filter { levels[$0] == level }.map { AbiturBWCourse(id, halfYear: $0) }
        }

        /// Taken as a Leistungsfach in at least one half-year.
        public var isLeistungsfach: Bool { levels.values.contains(Level.leistungsfach) }

        /// Taken in all four half-years (R-06: "4 courses").
        public var isTakenInAllHalfYears: Bool {
            levels.count == AbiturBWRules.fullSubjectCourseCount
        }

        /// `af1`, `af2` or `af3`; `nil` for no Aufgabenfeld or an unknown subject.
        public var aufgabenfeld: String? {
            AbiturBWRules.requiredAufgabenfelder.first { tags.contains($0) }
        }
    }

    /// The subjects with at least one course, in workspace order.
    public var subjects: [Subject]
    /// The oral exam subjects (R-13), as chosen so far.
    public var oralSubjects: [SubjectID]
    public var besondereLernleistung: BesondereLernleistung?

    public init(
        subjects: [Subject], oralSubjects: [SubjectID] = [],
        besondereLernleistung: BesondereLernleistung? = nil
    ) {
        self.subjects = subjects
        self.oralSubjects = oralSubjects
        self.besondereLernleistung = besondereLernleistung
    }

    public func subject(_ id: SubjectID) -> Subject? {
        subjects.first { $0.id == id }
    }

    /// The subjects taken as Leistungsfach, in workspace order.
    public var leistungsfaecher: [Subject] { subjects.filter(\.isLeistungsfach) }

    /// Every course, by subject (workspace order), then half-year.
    public var courses: [AbiturBWCourse] { subjects.flatMap(\.courses) }

    /// The oral exam subjects without repeats, in the order chosen.
    public var uniqueOralSubjects: [SubjectID] {
        var seen = Set<SubjectID>()
        return oralSubjects.filter { seen.insert($0).inserted }
    }
}

extension AbiturBWProfile {
    /// The setup structure of `workspace`: its courses (enrollments in the four half-years, by the
    /// terms' `index`), catalog tags, oral subjects and BLL. Enrollments in a term outside the
    /// four half-years or of an unknown subject are left out; if a subject has two enrollments
    /// in one half-year, the first one counts.
    public func plan(for workspace: Workspace) throws(AbiturBWStateError) -> AbiturBWPlan {
        let state = try state(of: workspace.profile)
        let enrollments = halfYearEnrollments(workspace)
        let subjects = workspace.subjects.compactMap { subject -> AbiturBWPlan.Subject? in
            guard let byHalfYear = enrollments[subject.id], !byHalfYear.isEmpty else { return nil }
            let tags = subject.catalogKey.flatMap { catalogEntry($0)?.tags } ?? []
            return AbiturBWPlan.Subject(
                id: subject.id, catalogKey: subject.catalogKey, tags: tags,
                levels: byHalfYear.mapValues(\.levelKey))
        }
        return AbiturBWPlan(
            subjects: subjects, oralSubjects: state.oralSubjects,
            besondereLernleistung: state.besondereLernleistung)
    }

    /// The term of each course of `plan(for: workspace)`.
    func courseTerms(_ workspace: Workspace) -> [AbiturBWCourse: TermID] {
        var terms: [AbiturBWCourse: TermID] = [:]
        for (subjectID, byHalfYear) in halfYearEnrollments(workspace) {
            for (halfYear, enrollment) in byHalfYear {
                terms[AbiturBWCourse(subjectID, halfYear: halfYear)] = enrollment.termID
            }
        }
        return terms
    }

    /// The enrollment of each subject per half-year (by the terms' `index`): enrollments in a
    /// term outside the four half-years are left out, and the first one of a subject in a
    /// half-year wins.
    private func halfYearEnrollments(_ workspace: Workspace) -> [SubjectID: [Int: Enrollment]] {
        var halfYearOfTerm: [TermID: Int] = [:]
        for term in workspace.terms where halfYearOfTerm[term.id] == nil {
            halfYearOfTerm[term.id] = term.index
        }
        var result: [SubjectID: [Int: Enrollment]] = [:]
        for enrollment in workspace.enrollments {
            guard let halfYear = halfYearOfTerm[enrollment.termID],
                AbiturBWRules.halfYears.contains(halfYear),
                result[enrollment.subjectID]?[halfYear] == nil
            else { continue }
            result[enrollment.subjectID, default: [:]][halfYear] = enrollment
        }
        return result
    }
}

import Foundation

private typealias Kind = AbiturBWKeys.Kind
private typealias Rules = AbiturBWRules

// MARK: - Inputs

/// The whole-point values the calculator works with. The caller decides where they come from
/// (official grades, estimates, projections: M4); the calculator only needs them complete.
public struct AbiturBWValues: Sendable, Equatable {
    /// Points of every course of the plan.
    public var coursePoints: [AbiturBWCourse: Int]
    /// Abitur exam parts of every exam subject.
    public var exams: [SubjectID: AbiturBWExamParts]

    public init(coursePoints: [AbiturBWCourse: Int] = [:], exams: [SubjectID: AbiturBWExamParts] = [:]) {
        self.coursePoints = coursePoints
        self.exams = exams
    }
}

/// The Abitur exam results of one subject, as points per exam kind key (`AbiturBWKeys.Kind`:
/// written, Kommunikation, practical, oral, additional oral, oral practical part).
public struct AbiturBWExamParts: Sendable, Hashable {
    public var points: [String: Int]

    public init(points: [String: Int] = [:]) {
        self.points = points
    }

    public init(
        written: Int? = nil, kommunikation: Int? = nil, practical: Int? = nil, oral: Int? = nil,
        oralAdditional: Int? = nil, oralPractical: Int? = nil
    ) {
        let pairs: [(String, Int?)] = [
            (Kind.written, written), (Kind.kommunikation, kommunikation), (Kind.practical, practical),
            (Kind.oral, oral), (Kind.oralAdditional, oralAdditional), (Kind.oralPractical, oralPractical),
        ]
        points = Dictionary(uniqueKeysWithValues: pairs.compactMap { key, value in value.map { (key, $0) } })
    }

    public subscript(kind: String) -> Int? { points[kind] }
}

/// Why the calculator can't produce a result.
public enum AbiturBWCalculationError: Error, Sendable, Equatable {
    /// Not exactly three Leistungsfächer, each in all four half-years (R-04).
    case leistungsfaecher
    /// More than two oral subjects, or one that is a Leistungsfach or has no courses (R-13).
    case invalidExamSubjects
    case missingCoursePoints([AbiturBWCourse])
    case missingExamParts(SubjectID, [String])
    /// A value outside 0…15 (R-01).
    case invalidPoints
    /// The BLL is to be counted but not every part is entered (R-11).
    case incompleteBesondereLernleistung
    /// A hand-made selection that isn't 40 courses of the plan, or doubles no Leistungsfächer.
    case invalidSelection
    /// No course set can meet R-06 (or the fixed BLL placement, R-18).
    case noLegalSelection([AbiturBWRequirement])
}

/// A Block I composition requirement (R-06, R-11, R-18) that can't be met.
public enum AbiturBWRequirement: String, Sendable, Hashable, CaseIterable {
    case deutsch
    case mathematik
    case geschichte
    case foreignLanguage
    case naturalScience
    case secondForeignLanguageOrScience
    case kunstMusik
    /// The courses that must count exceed 40 (R-06, R-13).
    case tooManyMandatoryCourses
    /// Fewer than 40 courses (38 with a BLL in Block I) to count.
    case notEnoughCourses
    /// A BLL fixed to Block II has no oral subject it may replace (R-18).
    case bllCannotReplaceOralSubject
}

// MARK: - Checks

/// One pass condition of R-12 or R-19, with the figure it looks at.
public struct AbiturBWCheck: Sendable, Hashable, Identifiable {
    public enum ID: String, Sendable, Hashable, CaseIterable {
        /// E_I ≥ 200.
        case blockIMinimum
        /// At most 8 counted courses below 5 points.
        case underpointCourses
        /// At most 3 of them in Leistungsfächern.
        case underpointLeistungsfachCourses
        /// No counted course with 0 points (V-06).
        case noZeroCountedCourse
        /// No compulsory course with 0 points (V-06, V-16).
        case noZeroCompulsoryCourse
        /// E_II ≥ 100.
        case blockIIMinimum
        /// At least 3 exam subjects with ≥ 20 points.
        case strongExamSubjects
        /// At least 2 of them written.
        case strongWrittenExamSubjects
        /// No exam subject below 4 points.
        case examSubjectMinimum

        /// The checks of Block I (R-12) this rule set runs, in order (V-06).
        public static var blockI: [ID] {
            [.blockIMinimum, .underpointCourses, .underpointLeistungsfachCourses]
                + (Rules.zeroFailsWhenCounted ? [.noZeroCountedCourse] : [])
                + (Rules.zeroFailsWhenCompulsory ? [.noZeroCompulsoryCourse] : [])
        }

        /// The checks of Block II (R-19), in order.
        public static let blockII: [ID] = [
            .blockIIMinimum, .strongExamSubjects, .strongWrittenExamSubjects, .examSubjectMinimum,
        ]

        /// The bound the checked figure must meet.
        public var bound: Bound {
            switch self {
            case .blockIMinimum: .atLeast(Rules.blockIMinimum)
            case .underpointCourses: .atMost(Rules.maxUnderpointCourses)
            case .underpointLeistungsfachCourses: .atMost(Rules.maxUnderpointLeistungsfachCourses)
            case .noZeroCountedCourse, .noZeroCompulsoryCourse, .examSubjectMinimum: .atMost(0)
            case .blockIIMinimum: .atLeast(Rules.blockIIMinimum)
            case .strongExamSubjects: .atLeast(Rules.strongExamSubjectCount)
            case .strongWrittenExamSubjects: .atLeast(Rules.strongWrittenExamSubjectCount)
            }
        }

        /// The rules (PLAN §6) the check rests on.
        public var ruleRefs: [String] {
            switch self {
            case .blockIMinimum: ["R-10", "R-12"]
            case .underpointCourses, .underpointLeistungsfachCourses: ["R-02", "R-12"]
            case .noZeroCountedCourse: ["R-12", "V-06"]
            case .noZeroCompulsoryCourse: ["R-12", "V-06", "V-16"]
            case .blockIIMinimum, .strongWrittenExamSubjects: ["R-19"]
            case .strongExamSubjects, .examSubjectMinimum: ["R-19", "V-08"]
            }
        }
    }

    public enum Bound: Sendable, Hashable {
        case atLeast(Int)
        case atMost(Int)
    }

    public var id: ID
    /// The figure checked, e.g. the number of courses below 5 points.
    public var value: Int
    public var bound: Bound
    public var ruleRefs: [String]

    public init(id: ID, value: Int, bound: Bound, ruleRefs: [String]) {
        self.id = id
        self.value = value
        self.bound = bound
        self.ruleRefs = ruleRefs
    }

    /// A check with its rule's bound and references (`ID.bound`, `ID.ruleRefs`).
    public init(_ id: ID, value: Int) {
        self.init(id: id, value: value, bound: id.bound, ruleRefs: id.ruleRefs)
    }

    public var passed: Bool {
        switch bound {
        case .atLeast(let limit): value >= limit
        case .atMost(let limit): value <= limit
        }
    }
}

// MARK: - Block I

/// Why a course counts in Block I (D-05). Ordered like R-06; a course that meets several
/// requirements shows the first.
public enum AbiturBWCountReason: Int, Sendable, Hashable, Comparable, CaseIterable {
    case leistungsfach
    case deutsch
    case mathematik
    case foreignLanguage
    case naturalScience
    case geschichte
    case geographieGemeinschaftskunde
    case kunstMusik
    case oralExamSubject
    case secondForeignLanguageOrScience
    /// Chosen freely, as one of the best remaining courses.
    case free

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// The counted courses of Block I and how they are weighted.
public struct AbiturBWSelection: Sendable, Equatable {
    /// The counted courses and why each counts.
    public var counted: [AbiturBWCourse: AbiturBWCountReason]
    /// The two Leistungsfächer that count twice (R-09).
    public var doubled: Set<SubjectID>
    /// The BLL counts in Block I as two courses (R-11).
    public var includesBLL: Bool

    public init(counted: [AbiturBWCourse: AbiturBWCountReason], doubled: Set<SubjectID>, includesBLL: Bool = false) {
        self.counted = counted
        self.doubled = doubled
        self.includesBLL = includesBLL
    }
}

public struct AbiturBWBlockIResult: Sendable, Equatable {
    /// P: the points of the counted courses, doubled courses twice, plus 2 × the BLL (R-10, R-11).
    public var weightedPoints: Int
    /// E_I (R-10).
    public var result: Int
    public var checks: [AbiturBWCheck]

    public var passed: Bool { checks.allSatisfy(\.passed) }

    public func check(_ id: AbiturBWCheck.ID) -> AbiturBWCheck? { checks.first { $0.id == id } }
}

public enum AbiturBWBlockI {
    /// Evaluates a given selection (R-10…R-12). Doesn't check the composition (R-06): that is
    /// the optimizer's job. Needs the points of every course of the plan (V-06 looks at
    /// uncounted compulsory courses too).
    public static func evaluate(
        _ selection: AbiturBWSelection, plan: AbiturBWPlan, coursePoints: [AbiturBWCourse: Int]
    ) throws(AbiturBWCalculationError) -> AbiturBWBlockIResult {
        let planCourses = plan.courses
        let leistungsfaecher = Set(plan.leistungsfaecher.map(\.id))
        let slots = Rules.countedCourseCount - (selection.includesBLL ? Rules.bllCourseCount : 0)
        guard selection.counted.count == slots,
            selection.counted.keys.allSatisfy(Set(planCourses).contains),
            selection.doubled.count == Rules.doubledLeistungsfachCount,
            selection.doubled.isSubset(of: leistungsfaecher)
        else { throw .invalidSelection }
        try validate(coursePoints, for: planCourses)

        var bllNote: Int?
        if selection.includesBLL {
            guard let bll = plan.besondereLernleistung, let note = Rules.bllGesamtnote(bll) else {
                throw .incompleteBesondereLernleistung
            }
            bllNote = note
        }

        var weighted = 0, underpoint = 0, underpointLF = 0, zeroCounted = 0
        for course in selection.counted.keys {
            let points = coursePoints[course] ?? 0
            weighted += selection.doubled.contains(course.subjectID) ? 2 * points : points
            if points < Rules.underpointBelow {
                underpoint += 1   // single weighting: a doubled course counts once
                if leistungsfaecher.contains(course.subjectID) { underpointLF += 1 }
            }
            if points == 0 { zeroCounted += 1 }
        }
        if let bllNote {
            weighted += Rules.bllCourseCount * bllNote
            if bllNote < Rules.underpointBelow { underpoint += Rules.bllCountsAsUnderpointCourses }  // V-14
            if bllNote == 0 { zeroCounted += Rules.bllCountsAsUnderpointCourses }
        }
        let zeroCompulsory = plan.subjects.filter(Rules.isCompulsoryForZeroCheck)
            .flatMap(\.courses).filter { coursePoints[$0] == 0 }.count

        let result = Rules.blockIResult(weightedPoints: weighted)
        let figures: [AbiturBWCheck.ID: Int] = [
            .blockIMinimum: result, .underpointCourses: underpoint, .underpointLeistungsfachCourses: underpointLF,
            .noZeroCountedCourse: zeroCounted, .noZeroCompulsoryCourse: zeroCompulsory,
        ]
        let checks = AbiturBWCheck.ID.blockI.map { AbiturBWCheck($0, value: figures[$0] ?? 0) }
        return AbiturBWBlockIResult(weightedPoints: weighted, result: result, checks: checks)
    }

    static func validate(
        _ coursePoints: [AbiturBWCourse: Int], for courses: [AbiturBWCourse]
    ) throws(AbiturBWCalculationError) {
        let missing = courses.filter { coursePoints[$0] == nil }
        guard missing.isEmpty else { throw .missingCoursePoints(missing) }
        guard courses.allSatisfy({ Rules.pointsRange.contains(coursePoints[$0] ?? 0) }) else {
            throw .invalidPoints
        }
    }
}

// MARK: - Block II

public enum AbiturBWExamRole: Sendable, Hashable {
    /// A Leistungsfach (written exam, optionally an additional oral one).
    case written
    case oral
    /// A BLL in place of an oral subject (R-18).
    case besondereLernleistung
}

public struct AbiturBWExamSubjectResult: Sendable, Hashable {
    /// `nil` for the BLL.
    public var subjectID: SubjectID?
    public var role: AbiturBWExamRole
    /// The ×4 result, 0…60 (R-14).
    public var points: Int

    public init(subjectID: SubjectID?, role: AbiturBWExamRole, points: Int) {
        self.subjectID = subjectID
        self.role = role
        self.points = points
    }
}

public struct AbiturBWBlockIIResult: Sendable, Equatable {
    public var subjects: [AbiturBWExamSubjectResult]
    /// E_II.
    public var result: Int
    public var checks: [AbiturBWCheck]

    public var passed: Bool { checks.allSatisfy(\.passed) }

    public func check(_ id: AbiturBWCheck.ID) -> AbiturBWCheck? { checks.first { $0.id == id } }
}

public enum AbiturBWBlockII {
    /// The exam parts a subject needs in a role (R-14…R-17). An additional oral exam is always
    /// optional.
    public static func requiredParts(of subject: AbiturBWPlan.Subject, as role: AbiturBWExamRole) -> [String] {
        switch role {
        case .written:
            if let key = subject.catalogKey, Rules.modernForeignLanguages.contains(key) {
                return [Kind.written, Kind.kommunikation]
            }
            return Rules.hasPracticalWrittenPart(subject) ? [Kind.written, Kind.practical] : [Kind.written]
        case .oral:
            return Rules.hasPracticalOralPart(subject) ? [Kind.oral, Kind.oralPractical] : [Kind.oral]
        case .besondereLernleistung:
            return []
        }
    }

    /// The ×4 result of one exam subject (R-14…R-17, V-02…V-05, V-17).
    public static func result(
        of subject: AbiturBWPlan.Subject, as role: AbiturBWExamRole, parts: AbiturBWExamParts?
    ) throws(AbiturBWCalculationError) -> Int {
        let parts = parts ?? AbiturBWExamParts()
        let required = requiredParts(of: subject, as: role)
        let missing = required.filter { parts[$0] == nil }
        guard missing.isEmpty else { throw .missingExamParts(subject.id, missing) }
        let used = required + [Kind.oralAdditional]
        guard used.allSatisfy({ parts[$0].map(Rules.pointsRange.contains) ?? true }) else {
            throw .invalidPoints
        }
        let additional = parts[Kind.oralAdditional]
        // Required parts are present (checked above).
        func value(_ kind: String) -> Int { parts[kind] ?? 0 }

        switch role {
        case .written:
            let s: Rational
            if required.contains(Kind.kommunikation) {
                s = Rules.foreignLanguageWrittenResult(written: value(Kind.written),
                                                       kommunikation: value(Kind.kommunikation))
            } else if required.contains(Kind.practical) {
                s = Rules.writtenPracticalResult(written: value(Kind.written), practical: value(Kind.practical))
            } else {
                s = Rational(value(Kind.written))
            }
            return Rules.writtenExamSubjectResult(written: s, additionalOral: additional)
        case .oral:
            var m = required.contains(Kind.oralPractical)
                ? Rules.oralPracticalResult(oral: value(Kind.oral), practical: value(Kind.oralPractical))
                : Rational(value(Kind.oral))
            if let additional { m = Rules.oralWithAdditionalResult(oral: m, additional: additional) }
            return Rules.oralExamSubjectResult(oral: m)
        case .besondereLernleistung:
            throw .invalidExamSubjects
        }
    }

    /// The ×4 result of a BLL in Block II (R-18).
    public static func bllResult(gesamtnote: Int) -> Int {
        Rules.examSubjectWeight * gesamtnote
    }

    /// E_II and the checks of R-19 for the five exam subjects.
    public static func evaluate(_ subjects: [AbiturBWExamSubjectResult]) -> AbiturBWBlockIIResult {
        let total = subjects.map(\.points).reduce(0, +)
        let checked = subjects.filter { $0.role != .besondereLernleistung || Rules.bllCountsAsExamSubject }  // V-08
        let strong = checked.filter { $0.points >= Rules.strongExamSubjectPoints }
        let checks = [
            AbiturBWCheck(.blockIIMinimum, value: total),
            AbiturBWCheck(.strongExamSubjects, value: strong.count),
            AbiturBWCheck(.strongWrittenExamSubjects, value: strong.filter { $0.role == .written }.count),
            AbiturBWCheck(.examSubjectMinimum, value: checked.filter { $0.points < Rules.examSubjectMinimumPoints }.count),
        ]
        return AbiturBWBlockIIResult(subjects: subjects, result: total, checks: checks)
    }
}

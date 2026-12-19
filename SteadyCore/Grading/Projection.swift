import Foundation

/// Which values a report may use for what isn't known yet (PLAN D-04).
public enum ProjectionPolicy: Sendable, Hashable {
    /// Official values and estimates only; everything else stays missing.
    case knownValuesOnly
    /// Missing values are projected (D-04) and marked as such (D-43).
    case projectMissing
}

/// One course: a subject in a term. Encodes as the JSON object key
/// "<subject UUID>/<term UUID>" (profile states store per-course values with it).
public struct CourseKey: Sendable, Hashable, Codable, CodingKeyRepresentable {
    public var subjectID: SubjectID
    public var termID: TermID

    public init(subjectID: SubjectID, termID: TermID) {
        self.subjectID = subjectID
        self.termID = termID
    }

    private var stringValue: String { "\(subjectID.rawValue.uuidString)/\(termID.rawValue.uuidString)" }

    private init?(stringValue: String) {
        let parts = stringValue.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, let subject = UUID(uuidString: String(parts[0])),
            let term = UUID(uuidString: String(parts[1]))
        else { return nil }
        self.init(subjectID: SubjectID(subject), termID: TermID(term))
    }

    private struct Key: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    public var codingKey: any CodingKey { Key(stringValue: stringValue) }

    public init?<T: CodingKey>(codingKey: T) {
        self.init(stringValue: codingKey.stringValue)
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        let string = try c.decode(String.self)
        guard let key = CourseKey(stringValue: string) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Not a course key: \(string)")
        }
        self = key
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(stringValue)
    }
}

/// Where a projected value comes from (D-04).
public enum ProjectionSource: Sendable, Hashable {
    /// The user's own assumption for this course.
    case override
    /// The subject's average over its known courses.
    case subjectAverage
}

/// The value of one course in a report (D-03, D-04, D-43). Derived, never stored.
public enum CourseValue: Sendable, Hashable {
    /// The official term grade.
    case official(GradeValue)
    /// The estimate from the course's graded work (D-03).
    case estimate(GradeEstimate)
    /// Assumed: the user's override or the subject's average (D-04).
    case projected(GradeEstimate, ProjectionSource)
    /// No basis yet: shown as such, never as 0.
    case missing

    /// `nil` for a missing value.
    public var state: ValueState? {
        switch self {
        case .official: .official
        case .estimate: .estimate
        case .projected: .projected
        case .missing: nil
        }
    }

    /// The exact numeric value; `nil` when missing or a symbol grade.
    public var numericValue: Rational? {
        switch self {
        case .official(let grade): grade.numericValue
        case .estimate(let estimate), .projected(let estimate, _): estimate.value
        case .missing: nil
        }
    }
}

/// The values of every enrolled course of a workspace (D-04).
public struct CourseValues: Sendable, Equatable {
    /// Every enrolled course, in enrollment order.
    public var courses: [CourseKey]
    /// The value of each enrolled course.
    public var values: [CourseKey: CourseValue]
    /// Each subject's current average over its known courses (each course's official grade,
    /// else its estimate). A subject without any known course has none.
    public var subjectAverages: [SubjectID: GradeEstimate]

    public init(
        courses: [CourseKey], values: [CourseKey: CourseValue], subjectAverages: [SubjectID: GradeEstimate]
    ) {
        self.courses = courses
        self.values = values
        self.subjectAverages = subjectAverages
    }

    /// The value of a course; `.missing` for a course that isn't enrolled.
    public subscript(course: CourseKey) -> CourseValue { values[course] ?? .missing }

    /// The provenance of all enrolled courses.
    public var provenance: Provenance {
        Provenance(states: courses.map { self[$0].state })
    }
}

extension GradingProfile {
    /// The value of every enrolled course (PLAN D-03, D-04), most certain first:
    /// 1. the official term grade (`TermResult`, if valid on the scale);
    /// 2. the estimate from the course's graded work (`termEstimate`);
    /// 3. with `.projectMissing`: the user's override for the course (if valid on the scale);
    /// 4. with `.projectMissing`: the subject's current average over its known courses;
    /// 5. otherwise missing ("no basis yet"), never 0.
    ///
    /// An override replaces only a projection; a course with graded work keeps its estimate
    /// (owner decision, 2026-12-16). The average is exact; a profile that needs whole values
    /// rounds it itself.
    ///
    /// An assessment without a term belongs to the one its date falls in (`calendar` decides
    /// the day, §5.2); outside every term it counts nowhere. Courses are the workspace's enrollments; a second enrollment of the
    /// same subject in the same term is ignored.
    public func courseValues(
        _ workspace: Workspace, policy: ProjectionPolicy, overrides: [CourseKey: GradeValue] = [:],
        calendar: Calendar
    ) -> CourseValues {
        var courses: [CourseKey] = []
        var enrolled = Set<CourseKey>()
        for enrollment in workspace.enrollments {
            let key = CourseKey(subjectID: enrollment.subjectID, termID: enrollment.termID)
            if enrolled.insert(key).inserted { courses.append(key) }
        }

        var official: [CourseKey: GradeValue] = [:]
        for result in workspace.termResults where scale.isValid(result.grade) {
            let key = CourseKey(subjectID: result.subjectID, termID: result.termID)
            if official[key] == nil { official[key] = result.grade }
        }
        var assessments: [CourseKey: [Assessment]] = [:]
        for assessment in workspace.assessments {
            guard let termID = workspace.termID(of: assessment, calendar: calendar) else { continue }
            assessments[CourseKey(subjectID: assessment.subjectID, termID: termID), default: []]
                .append(assessment)
        }

        var known: [CourseKey: CourseValue] = [:]
        var knownBySubject: [SubjectID: [Rational]] = [:]
        for course in courses {
            let value: CourseValue
            if let grade = official[course] {
                value = .official(grade)
            } else if let estimate = termEstimate(estimateInput(for: assessments[course] ?? [])) {
                value = .estimate(estimate)
            } else {
                continue
            }
            known[course] = value
            if let number = value.numericValue { knownBySubject[course.subjectID, default: []].append(number) }
        }
        let averages = knownBySubject.compactMapValues { numbers -> GradeEstimate? in
            guard let sum = numbers.checkedSum(), let mean = sum.divided(by: Rational(numbers.count)) else {
                return nil
            }
            return GradeEstimate(mean)
        }

        var values: [CourseKey: CourseValue] = [:]
        for course in courses {
            if let value = known[course] {
                values[course] = value
            } else if policy == .projectMissing, let override = overrides[course], scale.isValid(override),
                let estimate = GradeEstimate(override) {
                values[course] = .projected(estimate, .override)
            } else if policy == .projectMissing, let average = averages[course.subjectID] {
                values[course] = .projected(average, .subjectAverage)
            } else {
                values[course] = .missing
            }
        }
        return CourseValues(courses: courses, values: values, subjectAverages: averages)
    }
}

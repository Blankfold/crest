import Foundation

private typealias Kind = AbiturBWKeys.Kind

/// A course of the plan: its value (D-03, D-04) and the whole points the calculator uses.
public struct AbiturBWCourseValue: Sendable, Hashable {
    public var value: CourseValue
    /// Whole points (R-01); `nil` while the course has no basis yet.
    public var points: Int?

    public init(value: CourseValue, points: Int?) {
        self.value = value
        self.points = points
    }
}

/// One part of an Abitur exam (written, Kommunikation, practical, oral, …).
public struct AbiturBWExamPartValue: Sendable, Hashable {
    public enum Source: Sendable, Hashable {
        /// The graded exam result.
        case result
        /// The user's assumption (`AbiturBWState.examAssumptions`).
        case assumption
        /// D-04: the average of the subject's known courses.
        case subjectAverage
    }

    public var points: Int
    public var source: Source

    public init(points: Int, source: Source) {
        self.points = points
        self.source = source
    }

    /// Only a graded result is official; anything else is projected.
    public var state: ValueState { source == .result ? .official : .projected }
}

/// An exam subject (R-13) with its exam parts.
public struct AbiturBWExamSubjectValues: Sendable, Hashable {
    public var subjectID: SubjectID
    /// `.written` for a Leistungsfach, `.oral` for an oral subject.
    public var role: AbiturBWExamRole
    /// The parts with a value, by exam kind key. The additional oral exam only appears when it
    /// was taken or assumed.
    public var parts: [String: AbiturBWExamPartValue]
    /// The required parts (R-14…R-17) with no basis yet.
    public var missingParts: [String]
    /// The ×4 result (R-14), once every required part has a value.
    public var result: Int?

    /// The weakest state of the parts.
    public var state: ValueState { ValueState.weakest(parts.values.map(\.state)) }
}

/// Everything the Abitur report rests on: every course and exam part with its provenance, and
/// the calculator's best choice (PLAN D-04, D-05, §6.5). Derived, never stored.
public struct AbiturBWProjection: Sendable, Equatable {
    public var policy: ProjectionPolicy
    public var plan: AbiturBWPlan
    /// Every course of the plan.
    public var courses: [AbiturBWCourse: AbiturBWCourseValue]
    /// The Leistungsfächer (written), then the chosen oral subjects, in plan order.
    public var examSubjects: [AbiturBWExamSubjectValues]
    /// The best legal result (Block II `nil` while exam parts are missing or fewer than five
    /// exam subjects are chosen); `nil` while `calculationError` says why not.
    public var outcome: AbiturBWOutcome?
    public var calculationError: AbiturBWCalculationError?

    /// The courses and exam parts the report rests on: required parts with no basis count as
    /// missing.
    public var provenance: Provenance {
        let courseStates = plan.courses.map { courses[$0]?.value.state }
        let partStates = examSubjects.flatMap { subject in
            subject.parts.values.map { Optional($0.state) } + subject.missingParts.map { _ in nil }
        }
        return Provenance(states: courseStates + partStates)
    }

    public func course(_ course: AbiturBWCourse) -> AbiturBWCourseValue {
        courses[course] ?? AbiturBWCourseValue(value: .missing, points: nil)
    }

    public func examSubject(_ id: SubjectID) -> AbiturBWExamSubjectValues? {
        examSubjects.first { $0.subjectID == id }
    }

    /// Projection convention (not an Abitur rule; owner decision 2026-12-16): an estimate or a
    /// projected average enters the calculation as whole points (R-01), rounded half up, e.g.
    /// ≈ 9,5 → 10, ≈ 9,4 → 9.
    public static func wholePoints(_ value: Rational) -> Int {
        do {
            return try value.roundedHalfUp()
        } catch {
            preconditionFailure("Grades on the points scale are never negative: \(value)")
        }
    }
}

extension AbiturBWProfile {
    /// The values of every course and exam part, and the calculation on top of them (D-04):
    ///
    /// - Courses: official half-year grade > estimate > the user's override > the subject's
    ///   average over its known courses > no basis yet (`courseValues`). Overrides and averages
    ///   only with `.projectMissing`. Estimates and averages become whole points
    ///   (`AbiturBWProjection.wholePoints`).
    /// - Exam parts of the exam subjects: the graded result (the latest, if there are several)
    ///   > with `.projectMissing`, the user's assumption > the subject's average over its known
    ///   courses (every required part of a written or oral subject, D-04) > no basis yet. The
    ///   additional oral exam is optional and never projected from the average.
    ///
    /// The calculator runs on the whole points. Missing exam parts leave Block II open; missing
    /// course values leave both blocks open (`calculationError`).
    public func projection(
        _ workspace: Workspace, policy: ProjectionPolicy, calendar: Calendar
    ) throws(AbiturBWStateError) -> AbiturBWProjection {
        let state = try state(of: workspace.profile)
        let plan = try plan(for: workspace)
        let values = courseValues(
            workspace, policy: policy, overrides: overrides(state), calendar: calendar)

        var courses: [AbiturBWCourse: AbiturBWCourseValue] = [:]
        for (course, termID) in courseTerms(workspace) {
            let value = values[CourseKey(subjectID: course.subjectID, termID: termID)]
            let points: Int? = switch value {
            case .official(.integer(let points)): points
            case .official: nil   // not on the points scale (`courseValues` drops those)
            case .estimate(let estimate), .projected(let estimate, _):
                AbiturBWProjection.wholePoints(estimate.value)
            case .missing: nil
            }
            courses[course] = AbiturBWCourseValue(value: value, points: points)
        }

        let roles = plan.leistungsfaecher.map { ($0, AbiturBWExamRole.written) }
            + plan.uniqueOralSubjects.compactMap(plan.subject).filter { !$0.isLeistungsfach }.map { ($0, .oral) }
        let examSubjects = roles.map { subject, role in
            examSubjectValues(
                subject, role: role, results: examResults(workspace, subjectID: subject.id),
                assumption: policy == .projectMissing ? state.examAssumptions[subject.id] : nil,
                average: policy == .projectMissing ? values.subjectAverages[subject.id] : nil)
        }

        let calculatorValues = AbiturBWValues(
            coursePoints: courses.compactMapValues(\.points),
            exams: Dictionary(uniqueKeysWithValues: examSubjects.map { subject in
                (subject.subjectID, AbiturBWExamParts(points: subject.parts.mapValues(\.points)))
            }))
        var outcome: AbiturBWOutcome?
        var calculationError: AbiturBWCalculationError?
        do {
            outcome = try AbiturBWCalculator.calculate(plan, values: calculatorValues, examsMayBeIncomplete: true)
        } catch {
            calculationError = error
        }
        return AbiturBWProjection(
            policy: policy, plan: plan, courses: courses, examSubjects: examSubjects, outcome: outcome,
            calculationError: calculationError)
    }

    /// The same course values the report rests on; projected ones as the whole points it uses.
    public func gridValues(_ workspace: Workspace, calendar: Calendar) -> CourseValues {
        guard let state = try? state(of: workspace.profile) else {
            return courseValues(workspace, policy: .knownValuesOnly, calendar: calendar)
        }
        var values = courseValues(
            workspace, policy: .projectMissing, overrides: overrides(state), calendar: calendar)
        values.values = values.values.mapValues { value in
            guard case .projected(let estimate, let source) = value else { return value }
            let points = AbiturBWProjection.wholePoints(estimate.value)
            return .projected(GradeEstimate(Rational(points)), source)
        }
        return values
    }

    private func overrides(_ state: AbiturBWState) -> [CourseKey: GradeValue] {
        state.projectionOverrides.mapValues { .integer($0) }
    }

    /// The graded Abitur exam results of a subject by kind: valid points only, the latest by
    /// date if there are several (the later entry on the same day).
    private func examResults(_ workspace: Workspace, subjectID: SubjectID) -> [String: Int] {
        var latest: [String: (date: Date, points: Int)] = [:]
        for assessment in workspace.assessments
        where assessment.subjectID == subjectID && !assessment.isCancelled {
            guard Kind.examParts.contains(assessment.kindKey), case .integer(let points)? = assessment.grade,
                AbiturBWRules.pointsRange.contains(points)
            else { continue }
            if let current = latest[assessment.kindKey], current.date > assessment.date { continue }
            latest[assessment.kindKey] = (assessment.date, points)
        }
        return latest.mapValues(\.points)
    }

    private func examSubjectValues(
        _ subject: AbiturBWPlan.Subject, role: AbiturBWExamRole, results: [String: Int],
        assumption: ExamAssumption?, average: GradeEstimate?
    ) -> AbiturBWExamSubjectValues {
        let required = AbiturBWBlockII.requiredParts(of: subject, as: role)
        var parts: [String: AbiturBWExamPartValue] = [:]
        var missing: [String] = []
        for kind in required + [Kind.oralAdditional] {
            let assumed = assumption?.points[kind].flatMap { AbiturBWRules.pointsRange.contains($0) ? $0 : nil }
            if let points = results[kind] {
                parts[kind] = AbiturBWExamPartValue(points: points, source: .result)
            } else if let assumed {
                parts[kind] = AbiturBWExamPartValue(points: assumed, source: .assumption)
            } else if kind != Kind.oralAdditional, let average {
                parts[kind] = AbiturBWExamPartValue(
                    points: AbiturBWProjection.wholePoints(average.value), source: .subjectAverage)
            } else if kind != Kind.oralAdditional {
                missing.append(kind)
            }
        }
        let result = missing.isEmpty
            ? try? AbiturBWBlockII.result(
                of: subject, as: role, parts: AbiturBWExamParts(points: parts.mapValues(\.points)))
            : nil
        return AbiturBWExamSubjectValues(
            subjectID: subject.id, role: role, parts: parts, missingParts: missing, result: result)
    }
}

import Foundation

private typealias Kind = AbiturBWKeys.Kind

/// The assumptions the Abitur report lets the user make inline (§7.3, D-04): the points of a
/// course that has no grade and no graded work yet (`projectionOverrides`), and the points of
/// an Abitur exam part that has no result yet (`examAssumptions`).
///
/// Keys (`ReportAssumption.key`) are opaque to the app:
/// - `course:<subject UUID>/<term UUID>`
/// - `exam:<subject UUID>/<exam kind key>`
enum AbiturBWAssumption: Hashable {
    case course(CourseKey)
    case examPart(SubjectID, kind: String)

    private static let coursePrefix = "course:"
    private static let examPrefix = "exam:"

    var key: String {
        switch self {
        case .course(let course):
            "\(Self.coursePrefix)\(course.subjectID.rawValue.uuidString)/\(course.termID.rawValue.uuidString)"
        case .examPart(let subject, let kind):
            "\(Self.examPrefix)\(subject.rawValue.uuidString)/\(kind)"
        }
    }

    init?(key: String) {
        func split(_ rest: Substring) -> (UUID, String)? {
            guard let slash = rest.firstIndex(of: "/"), let id = UUID(uuidString: String(rest[..<slash])) else {
                return nil
            }
            return (id, String(rest[rest.index(after: slash)...]))
        }
        if key.hasPrefix(Self.coursePrefix),
            let (subject, rest) = split(key.dropFirst(Self.coursePrefix.count)), let term = UUID(uuidString: rest) {
            self = .course(CourseKey(subjectID: SubjectID(subject), termID: TermID(term)))
        } else if key.hasPrefix(Self.examPrefix),
            let (subject, kind) = split(key.dropFirst(Self.examPrefix.count)), Kind.examParts.contains(kind) {
            self = .examPart(SubjectID(subject), kind: kind)
        } else {
            return nil
        }
    }
}

extension AbiturBWProfile {
    public func assumption(for key: String, in selection: ProfileSelection) -> GradeValue? {
        guard let assumption = AbiturBWAssumption(key: key), let state = try? state(of: selection) else { return nil }
        let points: Int? = switch assumption {
        case .course(let course): state.projectionOverrides[course]
        case .examPart(let subject, let kind): state.examAssumptions[subject]?.points[kind]
        }
        return points.map { .integer($0) }
    }

    /// Accepts whole points 0–15 (R-01) or `nil` (back to automatic). An exam assumption left
    /// with no parts is removed.
    public func applyingAssumption(
        _ value: GradeValue?, for key: String, to selection: ProfileSelection
    ) -> ProfileSelection? {
        guard let assumption = AbiturBWAssumption(key: key), var state = try? state(of: selection) else {
            return nil
        }
        var points: Int?
        if let value {
            guard case .integer(let whole) = value, AbiturBWRules.pointsRange.contains(whole) else { return nil }
            points = whole
        }
        switch assumption {
        case .course(let course):
            state.projectionOverrides[course] = points
        case .examPart(let subject, let kind):
            var exam = state.examAssumptions[subject] ?? ExamAssumption()
            exam.points[kind] = points
            state.examAssumptions[subject] = exam.points.isEmpty ? nil : exam
        }
        return storing(state, in: selection)
    }
}

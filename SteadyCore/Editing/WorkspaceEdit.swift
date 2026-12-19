import Foundation

/// One change to the user's exams, official grades, study sessions or report assumptions that
/// can be taken back (PLAN §11 M7, M8, M9).
/// It holds only the record it touches, so undoing it leaves every later change alone.
public enum WorkspaceEdit: Sendable, Equatable {
    /// Adds (`before == nil`), changes or deletes (`after == nil`) an assessment. `index` is its
    /// position, so undoing a deletion puts it back where it was.
    case assessment(before: Assessment?, after: Assessment?, index: Int)
    /// Sets or clears the official grade of a course.
    case termResult(course: CourseKey, before: GradeValue?, after: GradeValue?)
    /// Adds, changes or deletes a study session, like `.assessment`.
    case session(before: StudySession?, after: StudySession?, index: Int)
    /// Sets or clears an assumption of the profile's report (D-04); `key` is the profile's
    /// own (`ReportAssumption.key`).
    case assumption(key: String, before: GradeValue?, after: GradeValue?)

    public var inverted: WorkspaceEdit {
        switch self {
        case .assessment(let before, let after, let index):
            .assessment(before: after, after: before, index: index)
        case .termResult(let course, let before, let after):
            .termResult(course: course, before: after, after: before)
        case .session(let before, let after, let index):
            .session(before: after, after: before, index: index)
        case .assumption(let key, let before, let after):
            .assumption(key: key, before: after, after: before)
        }
    }
}

extension Workspace {
    /// The edit that adds or changes `assessment`; `nil` if nothing would change.
    public func editSaving(_ assessment: Assessment) -> WorkspaceEdit? {
        if let index = assessments.firstIndex(where: { $0.id == assessment.id }) {
            guard assessments[index] != assessment else { return nil }
            return .assessment(before: assessments[index], after: assessment, index: index)
        }
        return .assessment(before: nil, after: assessment, index: assessments.count)
    }

    /// The edit that deletes an assessment; `nil` if there is none.
    public func editDeleting(_ id: AssessmentID) -> WorkspaceEdit? {
        guard let index = assessments.firstIndex(where: { $0.id == id }) else { return nil }
        return .assessment(before: assessments[index], after: nil, index: index)
    }

    /// The edit that sets (or with `nil` clears) a course's official grade; `nil` if nothing
    /// would change.
    public func editSettingResult(_ grade: GradeValue?, for course: CourseKey) -> WorkspaceEdit? {
        let current = officialGrade(of: course)
        guard current != grade else { return nil }
        return .termResult(course: course, before: current, after: grade)
    }

    /// The edit that adds or changes a study session; `nil` if nothing would change.
    public func editSaving(_ session: StudySession) -> WorkspaceEdit? {
        if let index = sessions.firstIndex(where: { $0.id == session.id }) {
            guard sessions[index] != session else { return nil }
            return .session(before: sessions[index], after: session, index: index)
        }
        return .session(before: nil, after: session, index: sessions.count)
    }

    /// The edit that deletes a study session; `nil` if there is none.
    public func editDeletingSession(_ id: SessionID) -> WorkspaceEdit? {
        guard let index = sessions.firstIndex(where: { $0.id == id }) else { return nil }
        return .session(before: sessions[index], after: nil, index: index)
    }

    /// The edit that sets (or with `nil` clears) the report assumption under `key`; `nil` if
    /// nothing would change or `profile` doesn't accept it.
    public func editSettingAssumption(
        _ value: GradeValue?, for key: String, profile: any GradingProfile
    ) -> WorkspaceEdit? {
        let current = profile.assumption(for: key, in: self.profile)
        guard current != value, profile.applyingAssumption(value, for: key, to: self.profile) != nil else {
            return nil
        }
        return .assumption(key: key, before: current, after: value)
    }

    public func officialGrade(of course: CourseKey) -> GradeValue? {
        termResults.first { $0.subjectID == course.subjectID && $0.termID == course.termID }?.grade
    }

    /// Applies an edit. A record of a subject that no longer exists is not brought back. An
    /// assumption goes through the workspace's profile in `profiles`.
    public mutating func apply(_ edit: WorkspaceEdit, profiles: ProfileRegistry = .shipped) {
        switch edit {
        case .assessment(let before, let after, let index):
            guard let id = (after ?? before)?.id else { return }
            let current = assessments.firstIndex { $0.id == id }
            guard let after else {
                if let current { assessments.remove(at: current) }
                return
            }
            guard subjects.contains(where: { $0.id == after.subjectID }) else { return }
            if let current {
                assessments[current] = after
            } else {
                assessments.insert(after, at: min(max(index, 0), assessments.count))
            }
        case .termResult(let course, _, let after):
            termResults.removeAll { $0.subjectID == course.subjectID && $0.termID == course.termID }
            guard let after, subjects.contains(where: { $0.id == course.subjectID }) else { return }
            termResults.append(
                TermResult(subjectID: course.subjectID, termID: course.termID, grade: after))
        case .session(let before, let after, let index):
            guard let id = (after ?? before)?.id else { return }
            let current = sessions.firstIndex { $0.id == id }
            guard let after else {
                if let current { sessions.remove(at: current) }
                return
            }
            guard subjects.contains(where: { $0.id == after.subjectID }) else { return }
            if let current {
                sessions[current] = after
            } else {
                sessions.insert(after, at: min(max(index, 0), sessions.count))
            }
        case .assumption(let key, _, let after):
            guard let grading = profiles.profile(for: self.profile),
                let selection = grading.applyingAssumption(after, for: key, to: self.profile)
            else { return }
            self.profile = selection
        }
    }
}

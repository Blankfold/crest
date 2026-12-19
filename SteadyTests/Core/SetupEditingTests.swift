import Foundation
import Testing
@testable import SteadyCore

/// Generic setup edits, run with the test-only profile.
@Suite struct SetupEditingTests {
    let profile = TestGrades16Profile()
    let day = Date(timeIntervalSince1970: 1_800_000_000)

    private func workspace(with names: [String]) -> Workspace {
        var workspace = profile.makeWorkspace(trackingStartedAt: day)
        workspace.subjects = names.map { Subject(name: $0) }
        for subject in workspace.subjects {
            workspace.enrollments.append(Enrollment(
                subjectID: subject.id, termID: workspace.terms[0].id, levelKey: "standard"))
        }
        return workspace
    }

    @Test func subjectWithoutCoursesIsArchivedOnlyIfItHasData() {
        var w = workspace(with: ["exam", "report", "session", "kept", "empty", "taken"])
        let ids = w.subjects.map(\.id)
        w.assessments = [Assessment(subjectID: ids[0], kindKey: "test", date: day)]
        w.termResults = [TermResult(subjectID: ids[1], termID: w.terms[0].id, grade: .integer(2))]
        w.sessions = [StudySession(subjectID: ids[2], intervals: [], source: .manual)]
        w.enrollments.removeAll { $0.subjectID != ids[5] }
        w.subjects[5].isArchived = true

        w.removeUnenrolledSubjects(keeping: [ids[3]])

        #expect(w.subjects.map(\.name) == ["exam", "report", "session", "kept", "taken"])
        #expect(w.subjects.map(\.isArchived) == [true, true, true, true, false])
        #expect(w.assessments.count == 1 && w.termResults.count == 1 && w.sessions.count == 1)
    }

    @Test func applyingASetupKeepsWhatHappenedSince() {
        var current = workspace(with: ["a", "b"])
        var draft = current
        // Since the draft was made: a subject was renamed and an exam added.
        current.subjects[0].name = "renamed"
        current.assessments = [Assessment(subjectID: current.subjects[0].id, kindKey: "test", date: day)]
        // The draft drops "b", adds "c" and sets a term date.
        draft.enrollments.removeAll { $0.subjectID == draft.subjects[1].id }
        let added = Subject(name: "c")
        draft.subjects.append(added)
        draft.enrollments.append(Enrollment(subjectID: added.id, termID: draft.terms[1].id, levelKey: "standard"))
        draft.terms[0].start = day

        profile.applySetup(draft, to: &current)

        #expect(current.subjects.map(\.name) == ["renamed", "c"])
        #expect(current.assessments.count == 1)
        #expect(current.enrollments == draft.enrollments)
        #expect(current.terms[0].start == day)
    }
}

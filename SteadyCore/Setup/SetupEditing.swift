extension Workspace {
    /// Takes over what a setup edit changes: new subjects, the courses and the term dates.
    /// Everything else (exams, grades, sessions, subjects' names) stays as it is here, so an
    /// edit made from an older copy doesn't undo later changes. The profile's own state is the
    /// profile's job (`GradingProfile.applySetup`).
    public mutating func adoptSetupFacts(from draft: Workspace) {
        let known = Set(subjects.map(\.id))
        subjects.append(contentsOf: draft.subjects.filter { !known.contains($0.id) })
        enrollments = draft.enrollments
        for edited in draft.terms {
            guard let index = terms.firstIndex(where: { $0.id == edited.id }) else { continue }
            terms[index].start = edited.start
            terms[index].end = edited.end
        }
    }

    /// Tidies subjects without any course after a setup edit. One that has exams, grades or
    /// study time, or is in `keeping`, is archived; one with nothing is removed. Never removes
    /// user data (K-2). A subject with a course is not archived.
    public mutating func removeUnenrolledSubjects(keeping: Set<SubjectID> = []) {
        let enrolled = Set(enrollments.map(\.subjectID))
        let withData = keeping
            .union(assessments.map(\.subjectID))
            .union(termResults.map(\.subjectID))
            .union(sessions.map(\.subjectID))
        subjects = subjects.compactMap { subject in
            var subject = subject
            if enrolled.contains(subject.id) {
                subject.isArchived = false
            } else if withData.contains(subject.id) {
                subject.isArchived = true
            } else {
                return nil
            }
            return subject
        }
    }
}

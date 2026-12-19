import SteadyCore
import SwiftUI

/// §7.3 Subjects: every subject's half-year grades at a glance; one subject in detail.
struct SubjectsView: View {
    let context: ExamContext
    let navigation: MainNavigation

    var body: some View {
        let values = context.profile.gridValues(context.workspace, calendar: SystemClock().calendar)
        if let subject = context.workspace.subjects.first(where: { $0.id == navigation.openSubject }) {
            SubjectDetailView(context: context, subject: subject, values: values) { navigation.openSubject = nil }
                .id(subject.id)
        } else {
            overview(values)
        }
    }

    private var terms: [Term] {
        context.workspace.terms.sorted { $0.index < $1.index }
    }

    private func overview(_ values: CourseValues) -> some View {
        let archived = context.workspace.subjects.filter(\.isArchived).sorted(by: ExamContext.byName)
        return ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                Grid(alignment: .leading, horizontalSpacing: Spacing.l, verticalSpacing: Spacing.s) {
                    GridRow {
                        Text("Subject")
                        ForEach(terms) { term in
                            Text(verbatim: term.name)
                                .gridColumnAlignment(.trailing)
                        }
                    }
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textSecondary)
                    Hairline().gridCellUnsizedAxes(.horizontal)
                    ForEach(context.activeSubjects) { row($0, values: values) }
                    if !archived.isEmpty {
                        Text("No longer taken")
                            .font(SteadyFont.sectionTitle)
                            .foregroundStyle(SteadyColor.textSecondary)
                            .padding(.top, Spacing.m)
                        ForEach(archived) { row($0, values: values) }
                    }
                }
                Text("≈ estimate from your graded work · italic and underlined: projected · –: no basis yet")
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textSecondary)
            }
            .padding(Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func row(_ subject: Subject, values: CourseValues) -> some View {
        GridRow {
            Button {
                navigation.openSubject = subject.id
            } label: {
                HStack(spacing: Spacing.s) {
                    Text(verbatim: subject.name)
                        .font(SteadyFont.body)
                        .foregroundStyle(SteadyColor.textPrimary)
                    Image(systemName: "chevron.right")
                        .font(SteadyFont.caption)
                        .foregroundStyle(SteadyColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .frame(minWidth: 180, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Shows the subject's grades and exams"))
            ForEach(terms) { term in
                CourseCell(
                    context: context, subject: subject, term: term,
                    value: values[CourseKey(subjectID: subject.id, termID: term.id)])
                .frame(minWidth: 72, alignment: .trailing)
            }
        }
        Hairline().gridCellUnsizedAxes(.horizontal)
    }
}

/// One course's value with its state (D-43). Empty if the subject isn't taken that half-year.
private struct CourseCell: View {
    let context: ExamContext
    let subject: Subject
    let term: Term
    let value: CourseValue

    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(subject.name), \(term.name): \(spoken)"))
    }

    private var isTaken: Bool {
        context.workspace.enrollments.contains { $0.subjectID == subject.id && $0.termID == term.id }
    }

    @ViewBuilder private var content: some View {
        if !isTaken {
            Text(verbatim: " ")
        } else if let text, let state = value.state {
            MarkedValue(text: text, state: state)
        } else {
            Text(verbatim: "–")
                .font(SteadyFont.value)
                .foregroundStyle(SteadyColor.textTertiary)
        }
    }

    private var text: String? {
        switch value {
        case .official(let grade):
            context.profile.scale.format(grade, locale: .current)
        case .estimate(let estimate):
            estimate.formatted(locale: .current)
        case .projected(let estimate, _):
            estimate.formatted(fractionDigits: estimate.value.isInteger ? 0 : 1, locale: .current)
        case .missing:
            nil
        }
    }

    private var spoken: String {
        guard isTaken else { return String(localized: "not taken") }
        guard let text else { return String(localized: "no basis yet") }
        switch value.state {
        case .estimate: return String(localized: "\(text), estimate")
        case .projected: return String(localized: "\(text), projected")
        case .official, nil: return text
        }
    }
}

/// One subject: its official grades per half-year and its exams.
private struct SubjectDetailView: View {
    let context: ExamContext
    let subject: Subject
    let values: CourseValues
    let back: () -> Void

    var body: some View {
        ExamList(context: context, groups: groups, showsSubject: false) {
            header
        }
    }

    private var terms: [Term] {
        context.workspace.terms.sorted { $0.index < $1.index }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Button(action: back) {
                Label("All Subjects", systemImage: "chevron.left")
            }
            .keyboardShortcut("[")
            Text(verbatim: subject.name)
                .font(SteadyFont.pageTitle)
                .foregroundStyle(SteadyColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: Spacing.l) {
                ForEach(terms) { term(card: $0) }
            }
            if groups.isEmpty {
                Text("No exams for this subject yet.")
                    .font(SteadyFont.label)
                    .foregroundStyle(SteadyColor.textSecondary)
            }
        }
        .padding(.vertical, Spacing.s)
    }

    private func term(card term: Term) -> some View {
        let course = CourseKey(subjectID: subject.id, termID: term.id)
        let official = context.workspace.officialGrade(of: course)
        let isTaken = context.workspace.enrollments.contains {
            $0.subjectID == subject.id && $0.termID == term.id
        }
        return VStack(alignment: .leading, spacing: Spacing.s) {
            Text(verbatim: term.name)
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
            CourseCell(context: context, subject: subject, term: term, value: values[course])
            if isTaken || official != nil {
                Text("Official grade")
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textSecondary)
                    .accessibilityHidden(true)
                GradePicker(
                    label: "Official grade", scale: context.profile.scale,
                    grade: Binding(get: { official }, set: { context.setOfficialGrade($0, for: course) }))
                .labelsHidden()
                .fixedSize()
                .disabled(!context.canEdit)
                .accessibilityLabel(Text("Official grade, \(term.name)"))
            } else {
                Text("not taken")
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textTertiary)
            }
            if let studied = studyTime[term.id], studied >= 60 {
                Text("\(StudyText.duration(studied)) studied")
                    .accessibilityLabel(Text("\(StudyText.spokenDuration(studied)) studied"))
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textSecondary)
            }
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SteadyColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }

    /// Study time per half-year, by the day each session starts.
    private var studyTime: [TermID: TimeInterval] {
        context.workspace.studyTimeByTerm(of: subject.id, calendar: SystemClock().calendar)
    }

    private var groups: [ExamGroup] {
        let calendar = SystemClock().calendar
        let exams = context.workspace.assessments
            .filter { $0.subjectID == subject.id }
            .sorted { $0.examMoment(calendar: calendar) < $1.examMoment(calendar: calendar) }
        let isFinal = { (exam: Assessment) in
            context.profile.assessmentKind(exam.kindKey)?.isFinalExam == true
        }
        var groups = terms.map { term in
            ExamGroup(
                id: term.id.description, title: Text(verbatim: term.name), kind: .record,
                exams: exams.filter {
                    !isFinal($0) && context.workspace.termID(of: $0, calendar: calendar) == term.id
                })
        }
        groups.append(ExamGroup(
            id: "final", title: Text("Final exams"), kind: .record, exams: exams.filter(isFinal)))
        groups.append(ExamGroup(
            id: "other", title: Text("Outside the half-years"), kind: .record,
            exams: exams.filter { !isFinal($0) && context.workspace.termID(of: $0, calendar: calendar) == nil }))
        return groups.filter { !$0.exams.isEmpty }
    }
}

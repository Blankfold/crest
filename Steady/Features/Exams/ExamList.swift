import SteadyCore
import SwiftUI

/// A titled group of exams.
struct ExamGroup: Identifiable {
    enum Kind {
        /// Past and ungraded: offers the grade right in the row.
        case needsGrade
        /// Still to come: shows the countdown.
        case upcoming
        /// All of a subject's exams.
        case record
    }

    let id: String
    let title: Text
    let kind: Kind
    let exams: [Assessment]
}

/// Exams in groups. Double-click or Return edits one, ⌫ deletes it (⌘Z brings it back).
struct ExamList<Header: View>: View {
    let context: ExamContext
    let groups: [ExamGroup]
    var showsSubject = true
    @ViewBuilder var header: Header
    @State private var selection: AssessmentID?

    var body: some View {
        List(selection: $selection) {
            header
                .selectionDisabled()
                .listRowSeparator(.hidden)
            ForEach(groups) { group in
                Section {
                    ForEach(group.exams) { exam in
                        ExamRow(context: context, exam: exam, kind: group.kind, showsSubject: showsSubject)
                            .tag(exam.id)
                    }
                } header: {
                    group.title
                        .font(SteadyFont.sectionTitle)
                        .foregroundStyle(SteadyColor.textPrimary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .contextMenu(forSelectionType: AssessmentID.self) { ids in
            if let id = ids.first {
                Button("Edit Exam…") { edit(id) }
                Button("Delete Exam", role: .destructive) { context.delete(id) }
                    .disabled(!context.canEdit)
            }
        } primaryAction: { ids in
            if let id = ids.first { edit(id) }
        }
        // Edit › Delete, while the list has keyboard focus.
        .onDeleteCommand(perform: deleteSelection)
        // ⌫ whenever an exam is selected, whether or not the list has the focus (selecting a
        // row doesn't always give it). The editor sheet is its own window, so typing there
        // never reaches this.
        .background {
            Button("Delete Exam", action: deleteSelection)
                .keyboardShortcut(.delete, modifiers: [])
                .disabled(selection == nil || !context.canEdit)
                .opacity(0)
                .accessibilityHidden(true)
        }
    }

    private func deleteSelection() {
        guard let id = selection else { return }
        selection = nil
        context.delete(id)
    }

    private func edit(_ id: AssessmentID) {
        guard let exam = context.workspace.assessments.first(where: { $0.id == id }) else { return }
        context.open(AssessmentDraft(editing: exam))
    }
}

private struct ExamRow: View {
    let context: ExamContext
    let exam: Assessment
    let kind: ExamGroup.Kind
    let showsSubject: Bool

    private let clock = SystemClock()

    var body: some View {
        HStack(alignment: .center, spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: showsSubject ? context.subjectName(exam.subjectID) : kindName)
                    .font(SteadyFont.body)
                    .foregroundStyle(SteadyColor.textPrimary)
                if !detail.isEmpty {
                    Text(verbatim: detail)
                        .accessibilityLabel(Text(verbatim: spokenDetail))
                        .font(SteadyFont.label)
                        .foregroundStyle(SteadyColor.textSecondary)
                }
            }
            Spacer(minLength: Spacing.m)
            Text(verbatim: when)
                .font(SteadyFont.label)
                .foregroundStyle(SteadyColor.textSecondary)
            trailing
                .frame(minWidth: 96, alignment: .trailing)
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text("Edit Exam…")) { context.open(AssessmentDraft(editing: exam)) }
    }

    @ViewBuilder private var trailing: some View {
        if exam.isCancelled {
            Text("Cancelled")
                .font(SteadyFont.label)
                .foregroundStyle(SteadyColor.textSecondary)
        } else if let grade = exam.grade {
            MarkedValue(text: context.profile.scale.format(grade, locale: .current))
        } else if kind == .upcoming {
            Text(verbatim: countdown)
                .font(SteadyFont.value)
                .foregroundStyle(SteadyColor.textPrimary)
        } else if kind == .needsGrade {
            GradePicker(label: "Grade", scale: context.profile.scale, grade: gradeBinding)
                .labelsHidden()
                .fixedSize()
                .disabled(!context.canEdit)
                .accessibilityLabel(Text("Grade for \(context.subjectName(exam.subjectID)), \(when)"))
        } else {
            // Missing grades are marked, never nagged about (D-42).
            Text(verbatim: "–")
                .foregroundStyle(SteadyColor.textTertiary)
                .accessibilityLabel(Text("No grade"))
        }
    }

    private var gradeBinding: Binding<GradeValue?> {
        Binding(get: { exam.grade }, set: { grade in
            var graded = exam
            graded.grade = grade
            context.save(graded, as: "Enter Grade")
        })
    }

    private var kindName: String {
        context.profile.assessmentKind(exam.kindKey).map { String(localized: $0.name) } ?? exam.kindKey
    }

    private var detail: String {
        joined(studied(StudyText.duration))
    }

    /// The same line with the study time in full words, for VoiceOver.
    private var spokenDetail: String {
        joined(studied(StudyText.spokenDuration))
    }

    private func joined(_ studied: String?) -> String {
        [showsSubject ? kindName : nil, exam.title, studied].compactMap(\.self).joined(separator: " · ")
    }

    /// The study time before this exam, once there is some (§7.3).
    private func studied(_ format: (TimeInterval) -> String) -> String? {
        let time = context.studyTime(for: exam.id)
        guard time >= 60, !exam.isCancelled else { return nil }
        return String(localized: "\(format(time)) studied")
    }

    private var when: String {
        let day = StudyText.day(exam.date)
        guard exam.time != nil else { return day }
        let time = exam.examMoment(calendar: clock.calendar).formatted(date: .omitted, time: .shortened)
        return "\(day), \(time)"
    }

    /// "today", "tomorrow", "in 4 days", in the app's language.
    private var countdown: String {
        StudyText.countdown(days: clock.calendarDays(until: exam.date))
    }
}

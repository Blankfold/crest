import SteadyCore
import SwiftUI

/// Adds or edits one exam (§7.3 "Exam detail"). Changes apply on Save; ⌘Z takes them back.
struct ExamEditorView: View {
    let context: ExamContext
    @State var draft: AssessmentDraft
    @Environment(\.dismiss) private var dismiss

    private let clock = SystemClock()

    var body: some View {
        VStack(spacing: 0) {
            Text(draft.isNew ? "New Exam" : "Edit Exam")
                .font(SteadyFont.pageTitle)
                .foregroundStyle(SteadyColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.l)
            Form {
                what
                when
                result
                if !draft.isNew {
                    studyTime
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            Hairline()
            buttons
        }
        .frame(width: 480, height: 560)
        .background(SteadyColor.canvas)
    }

    private var what: some View {
        Section {
            Picker("Subject", selection: $draft.assessment.subjectID) {
                ForEach(subjects) { subject in
                    Text(verbatim: subject.name).tag(subject.id)
                }
            }
            Picker("Kind", selection: kind) {
                kindOptions(isFinal: false)
                Divider()
                kindOptions(isFinal: true)
            }
            TextField("Title", text: title, prompt: Text("Optional"))
        }
    }

    private func kindOptions(isFinal: Bool) -> some View {
        ForEach(context.profile.assessmentKinds.filter { $0.isFinalExam == isFinal }, id: \.key) { kind in
            Text(kind.name).tag(kind.key)
        }
    }

    private var when: some View {
        Section {
            LabeledContent("Date") {
                DateField(label: "Date", date: $draft.assessment.date)
            }
            Toggle("Has a start time", isOn: hasTime)
            if draft.assessment.time != nil {
                DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
            }
            if !isFinalExam {
                Picker("Half-year", selection: $draft.assessment.termID) {
                    Text(automaticTermTitle).tag(TermID?.none)
                    ForEach(context.workspace.terms.sorted { $0.index < $1.index }) { term in
                        Text(verbatim: term.name).tag(TermID?.some(term.id))
                    }
                }
                if let note = termNote {
                    Text(note)
                        .font(SteadyFont.label)
                        .foregroundStyle(SteadyColor.textSecondary)
                }
            }
        }
    }

    private var result: some View {
        Section {
            GradePicker(label: "Grade", scale: context.profile.scale, grade: $draft.assessment.grade)
            if !isFinalExam {
                Picker("Weight", selection: $draft.assessment.weight) {
                    Text("Default (\(format(defaultWeight)))").tag(Rational?.none)
                    Divider()
                    ForEach(draft.weightChoices, id: \.self) { weight in
                        Text(verbatim: format(weight)).tag(Rational?.some(weight))
                    }
                }
            }
            Toggle("Study time may count toward this exam", isOn: $draft.assessment.isStudyTarget)
            Toggle("Exclude from Insights", isOn: $draft.assessment.excludedFromInsights)
            Toggle("Cancelled", isOn: $draft.assessment.isCancelled)
        }
    }

    /// The sessions counted for this exam as it is saved (§7.3 "Exam detail").
    private var studyTime: some View {
        let sessions = context.workspace.sessions(countingToward: draft.assessment.id, calendar: clock.calendar)
        return Section {
            if sessions.isEmpty {
                Text("No study time counted for this exam yet.")
                    .font(SteadyFont.label)
                    .foregroundStyle(SteadyColor.textSecondary)
            } else {
                ForEach(sessions) { session in
                    LabeledContent {
                        Text(verbatim: StudyText.duration(session.duration))
                            .font(SteadyFont.label)
                            .accessibilityLabel(Text(verbatim: StudyText.spokenDuration(session.duration)))
                    } label: {
                        Text(verbatim: StudyText.day(session.start ?? draft.assessment.date))
                            .font(SteadyFont.label)
                    }
                }
                LabeledContent("Total") {
                    let total = sessions.reduce(0) { $0 + $1.duration }
                    Text(verbatim: StudyText.duration(total))
                        .font(SteadyFont.value)
                        .accessibilityLabel(Text(verbatim: StudyText.spokenDuration(total)))
                }
            }
        } header: {
            Text("Study time")
        } footer: {
            Text("Sessions of this subject since the exam before it, or pinned to this one in the Study Log.")
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
        }
    }

    private var buttons: some View {
        HStack {
            if !draft.isNew {
                Button("Delete Exam", role: .destructive) {
                    context.delete(draft.assessment.id)
                    dismiss()
                }
                .buttonStyle(.steadySecondary)
                .disabled(!context.canEdit)
            }
            Spacer()
            Button("Cancel", role: .cancel) { dismiss() }
                .buttonStyle(.steadySecondary)
                .keyboardShortcut(.cancelAction)
            Button("Save") {
                context.save(draft.result(calendar: clock.calendar), as: draft.isNew ? "Add Exam" : "Edit Exam")
                dismiss()
            }
            .buttonStyle(.steadyPrimary)
            .keyboardShortcut(.defaultAction)
            .disabled(!context.canEdit)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.m)
    }

    // MARK: Values

    /// The subjects still taken, plus this exam's own if it isn't any more.
    private var subjects: [Subject] {
        context.workspace.subjects
            .filter { !$0.isArchived || $0.id == draft.assessment.subjectID }
            .sorted(by: ExamContext.byName)
    }

    private var assessmentKind: AssessmentKind? {
        context.profile.assessmentKind(draft.assessment.kindKey)
    }

    private var isFinalExam: Bool { assessmentKind?.isFinalExam == true }

    private var defaultWeight: Rational { assessmentKind?.defaultWeight ?? .one }

    private var kind: Binding<String> {
        Binding(
            get: { draft.assessment.kindKey },
            set: { draft.setKind($0, profile: context.profile) })
    }

    private var title: Binding<String> {
        Binding(get: { draft.assessment.title ?? "" }, set: { draft.assessment.title = $0 })
    }

    private var hasTime: Binding<Bool> {
        Binding(
            get: { draft.assessment.time != nil },
            set: { draft.assessment.time = $0 ? DateComponents(hour: 8, minute: 0) : nil })
    }

    private var time: Binding<Date> {
        Binding(
            get: {
                AppPreferences.date(
                    minutes: (draft.assessment.time?.hour ?? 0) * 60 + (draft.assessment.time?.minute ?? 0))
            },
            set: {
                let minutes = AppPreferences.minutes(of: $0)
                draft.assessment.time = DateComponents(hour: minutes / 60, minute: minutes % 60)
            })
    }

    private var derivedTerm: Term? {
        let id = context.workspace.termID(containing: draft.assessment.date, calendar: clock.calendar)
        return context.workspace.terms.first { $0.id == id }
    }

    private var automaticTermTitle: String {
        guard let term = derivedTerm else { return String(localized: "Automatic (none)") }
        return String(localized: "Automatic (\(term.name))")
    }

    /// Why this grade would count toward no estimate, if so.
    private var termNote: LocalizedStringKey? {
        guard let termID = draft.assessment.termID ?? derivedTerm?.id else {
            return "This date is outside every half-year, so the grade counts toward no estimate."
        }
        let isTaken = context.workspace.enrollments.contains {
            $0.subjectID == draft.assessment.subjectID && $0.termID == termID
        }
        return isTaken
            ? nil : "You don't take this subject in that half-year, so the grade counts toward no estimate."
    }

    private func format(_ weight: Rational) -> String {
        weight.doubleValue.formatted(.number.precision(.fractionLength(0...2)))
    }
}

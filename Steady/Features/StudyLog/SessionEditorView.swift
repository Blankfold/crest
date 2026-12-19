import SteadyCore
import SwiftUI

/// Adds or edits one study session (§7.3 Study log): subject, time blocks, the exam it counts
/// toward, a note. Changes apply on Save; ⌘Z takes them back.
struct SessionEditorView: View {
    let context: ExamContext
    @State var draft: SessionDraft
    @Environment(\.dismiss) private var dismiss

    private let clock = SystemClock()

    var body: some View {
        VStack(spacing: 0) {
            Text(draft.isNew ? "New Session" : "Edit Session")
                .font(SteadyFont.pageTitle)
                .foregroundStyle(SteadyColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.l)
            Form {
                Section {
                    Picker("Subject", selection: subject) {
                        ForEach(subjects) { subject in
                            Text(verbatim: subject.name).tag(subject.id)
                        }
                    }
                    Picker("Counts toward", selection: $draft.pinnedAssessmentID) {
                        Text(automaticTitle).tag(AssessmentID?.none)
                        if !exams.isEmpty { Divider() }
                        ForEach(exams) { exam in
                            Text(verbatim: examTitle(exam)).tag(AssessmentID?.some(exam.id))
                        }
                    }
                }
                Section {
                    ForEach($draft.spans) { $span in
                        HStack(spacing: Spacing.s) {
                            DatePicker("From", selection: $span.start, displayedComponents: [.date, .hourAndMinute])
                            DatePicker("To", selection: $span.end, displayedComponents: [.date, .hourAndMinute])
                            Button {
                                draft.removeSpan(span.id)
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(SteadyColor.textSecondary)
                            .help(Text("Remove Time Block"))
                            .accessibilityLabel(Text("Remove Time Block"))
                            .disabled(draft.spans.count < 2)
                        }
                    }
                    Button("Add Time Block") { draft.addSpan() }
                    LabeledContent("Total") {
                        Text(verbatim: StudyText.duration(draft.duration))
                            .font(SteadyFont.value)
                            .accessibilityLabel(Text(verbatim: StudyText.spokenDuration(draft.duration)))
                    }
                    if let problem {
                        Text(problem)
                            .font(SteadyFont.label)
                            .foregroundStyle(SteadyColor.textSecondary)
                    }
                } header: {
                    Text("Time blocks")
                } footer: {
                    Text("Breaks are the gaps between time blocks.")
                        .font(SteadyFont.caption)
                        .foregroundStyle(SteadyColor.textSecondary)
                }
                Section {
                    TextField("Note", text: $draft.note, prompt: Text("Optional"))
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            Hairline()
            buttons
        }
        .frame(width: 560, height: 560)
        .background(SteadyColor.canvas)
    }

    private var buttons: some View {
        HStack {
            if !draft.isNew {
                Button("Delete Session", role: .destructive) {
                    context.model.perform(
                        context.workspace.editDeletingSession(draft.id), undoManager: context.undoManager,
                        actionName: "Delete Session")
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
                if let session = draft.result() {
                    context.model.perform(
                        context.workspace.editSaving(session), undoManager: context.undoManager,
                        actionName: draft.isNew ? "Add Session" : "Edit Session")
                }
                dismiss()
            }
            .buttonStyle(.steadyPrimary)
            .keyboardShortcut(.defaultAction)
            .disabled(!context.canEdit || !draft.canSave)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.m)
    }

    // MARK: Values

    /// The subjects still taken, plus this session's own if it isn't any more.
    private var subjects: [Subject] {
        context.workspace.subjects
            .filter { !$0.isArchived || $0.id == draft.subjectID }
            .sorted(by: ExamContext.byName)
    }

    private var subject: Binding<SubjectID> {
        Binding(get: { draft.subjectID }, set: { draft.setSubject($0) })
    }

    /// The subject's exams it may be pinned to, by date.
    private var exams: [Assessment] {
        context.workspace.assessments
            .filter { $0.subjectID == draft.subjectID && (!$0.isCancelled || $0.id == draft.pinnedAssessmentID) }
            .sorted { $0.examMoment(calendar: clock.calendar) < $1.examMoment(calendar: clock.calendar) }
    }

    private func examTitle(_ exam: Assessment) -> String {
        let kind = context.profile.assessmentKind(exam.kindKey).map { String(localized: $0.name) } ?? exam.kindKey
        return [kind, exam.title, StudyText.day(exam.date)].compactMap(\.self).joined(separator: " · ")
    }

    /// "Automatic (<kind> · Mon, 21.12.)": the exam the session would count toward unpinned.
    private var automaticTitle: String {
        var unpinned = draft
        unpinned.pinnedAssessmentID = nil
        var workspace = context.workspace
        workspace.sessions = []
        let valid = unpinned.spans.filter { $0.end > $0.start }.map { DateInterval(start: $0.start, end: $0.end) }
        let session = StudySession(id: draft.id, subjectID: draft.subjectID, intervals: valid, source: .manual)
        let attribution = StudyAttribution(workspace, calendar: clock.calendar, extraSessions: [session])
        guard let id = attribution.examOfSession[draft.id],
            let exam = workspace.assessments.first(where: { $0.id == id })
        else { return String(localized: "Automatic (none yet)") }
        return String(localized: "Automatic (\(examTitle(exam)))")
    }

    private var problem: LocalizedStringKey? {
        switch draft.problems.first {
        case .noTime: "Add a time block."
        case .endsBeforeStart: "Each time block has to end after it starts."
        case .overlapping: "Time blocks can't overlap."
        case .tooShort: "Sessions under a minute aren't saved."
        case nil: nil
        }
    }
}

extension SessionDraft {
    /// A new session for the subject, the hour up to now.
    @MainActor static func new(for context: ExamContext) -> SessionDraft? {
        guard let subject = TimerAssignment.suggestedSubject(context.workspace, clock: SystemClock())
            ?? context.activeSubjects.first?.id
        else { return nil }
        return SessionDraft(subjectID: subject, clock: SystemClock())
    }
}

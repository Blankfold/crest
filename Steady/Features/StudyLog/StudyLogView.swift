import SteadyCore
import SwiftUI

/// §7.3 Study log: sessions by day, newest first. Double-click or Return edits one, ⌫ deletes
/// it (⌘Z brings it back).
struct StudyLogView: View {
    let context: ExamContext
    let openSession: (SessionDraft) -> Void
    let newSession: () -> Void
    @State private var selection: SessionID?

    private let clock = SystemClock()

    var body: some View {
        if context.workspace.sessions.isEmpty {
            EmptyStateView(
                title: "No study sessions yet",
                message: "Time you study with the timer, or add by hand, shows up here by day.",
                systemImage: "clock"
            ) {
                Button("Add Session…", action: newSession)
                    .buttonStyle(.steadySecondary)
                    .disabled(!canAdd)
            }
        } else {
            list
        }
    }

    private var canAdd: Bool { context.canEdit && !context.activeSubjects.isEmpty }

    private var list: some View {
        List(selection: $selection) {
            ForEach(days, id: \.start) { day in
                Section {
                    ForEach(day.sessions) { session in
                        SessionRow(context: context, session: session)
                            .tag(session.id)
                    }
                } header: {
                    HStack {
                        Text(verbatim: day.start.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                        Spacer()
                        Text(verbatim: StudyText.duration(day.total))
                            .accessibilityLabel(Text(verbatim: StudyText.spokenDuration(day.total)))
                    }
                    .font(SteadyFont.sectionTitle)
                    .foregroundStyle(SteadyColor.textPrimary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .contextMenu(forSelectionType: SessionID.self) { ids in
            if let id = ids.first {
                Button("Edit Session…") { edit(id) }
                Button("Delete Session", role: .destructive) { delete(id) }
                    .disabled(!context.canEdit)
            }
        } primaryAction: { ids in
            if let id = ids.first { edit(id) }
        }
        .onDeleteCommand(perform: deleteSelection)
        // ⌫ whenever a session is selected (see `ExamList`).
        .background {
            Button("Delete Session", action: deleteSelection)
                .keyboardShortcut(.delete, modifiers: [])
                .disabled(selection == nil || !context.canEdit)
                .opacity(0)
                .accessibilityHidden(true)
        }
    }

    private struct Day {
        let start: Date
        let sessions: [StudySession]
        var total: TimeInterval { sessions.reduce(0) { $0 + $1.duration } }
    }

    /// Sessions grouped by the day they start, newest day first, each day in time order.
    private var days: [Day] {
        let calendar = clock.calendar
        let grouped = Dictionary(grouping: context.workspace.sessions) {
            calendar.startOfDay(for: $0.start ?? .distantPast)
        }
        return grouped
            .map { day, sessions in
                Day(start: day, sessions: sessions.sorted { ($0.start ?? .distantPast) < ($1.start ?? .distantPast) })
            }
            .sorted { $0.start > $1.start }
    }

    private func edit(_ id: SessionID) {
        guard let session = context.workspace.sessions.first(where: { $0.id == id }) else { return }
        openSession(SessionDraft(editing: session))
    }

    private func delete(_ id: SessionID) {
        context.model.perform(
            context.workspace.editDeletingSession(id), undoManager: context.undoManager, actionName: "Delete Session")
    }

    private func deleteSelection() {
        guard let id = selection else { return }
        selection = nil
        delete(id)
    }
}

private struct SessionRow: View {
    let context: ExamContext
    let session: StudySession

    var body: some View {
        HStack(alignment: .center, spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: context.subjectName(session.subjectID))
                    .font(SteadyFont.body)
                    .foregroundStyle(SteadyColor.textPrimary)
                Text(verbatim: times)
                    .font(SteadyFont.label)
                    .foregroundStyle(SteadyColor.textSecondary)
                HStack(spacing: Spacing.xs) {
                    if session.pinnedAssessmentID != nil {
                        Image(systemName: "pin")
                            .accessibilityLabel(Text("Pinned"))
                    }
                    Text(verbatim: examText)
                }
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
                if let note = session.note {
                    Text(verbatim: note)
                        .font(SteadyFont.caption)
                        .foregroundStyle(SteadyColor.textSecondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: Spacing.m)
            Text(verbatim: StudyText.duration(session.duration))
                .font(SteadyFont.value)
                .foregroundStyle(SteadyColor.textPrimary)
                .accessibilityLabel(Text(verbatim: StudyText.spokenDuration(session.duration)))
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
    }

    /// "14:05–15:10, 15:30–16:00"; pauses are the gaps.
    private var times: String {
        session.intervals.sorted { $0.start < $1.start }
            .map { ($0.start..<$0.end).formatted(.interval.hour().minute()) }
            .joined(separator: ", ")
    }

    private var examText: String {
        guard let id = context.attribution.examOfSession[session.id],
            let exam = context.workspace.assessments.first(where: { $0.id == id })
        else { return String(localized: "Not counted toward an exam yet") }
        let kind = context.profile.assessmentKind(exam.kindKey).map { String(localized: $0.name) } ?? exam.kindKey
        return String(localized: "For: \(kind), \(StudyText.day(exam.date))")
    }
}

import AppKit
import SteadyCore
import SwiftUI

/// The popover (PLAN §7.2): the timer, the next three exams with their study time, past
/// exams that need a grade, and the footer.
struct MenuBarPopover: View {
    let model: AppModel
    let setUp: () -> Void
    let close: () -> Void
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            if model.dataState == .notSetUp {
                Text("Steady")
                    .font(SteadyFont.sectionTitle)
                    .foregroundStyle(SteadyColor.textPrimary)
                Button("Set Up Steady…") {
                    close()
                    setUp()
                }
            } else if let workspace = model.workspace, model.canUseTimer {
                TimerBlock(model: model, workspace: workspace)
                ExamsBlock(model: model, workspace: workspace)
            } else {
                Text("Steady")
                    .font(SteadyFont.sectionTitle)
                    .foregroundStyle(SteadyColor.textPrimary)
                Text("Steady can't use its data right now. Open Steady to see why.")
                    .font(SteadyFont.label)
                    .foregroundStyle(SteadyColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Hairline()
            footer
        }
        .font(SteadyFont.body)
        .foregroundStyle(SteadyColor.textPrimary)
        .padding(Spacing.m)
        .frame(width: 300, alignment: .leading)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Button("Open Steady") {
                close()
                openWindow(id: SceneID.main)
                NSApp.activate()
            }
            Button("Settings…") {
                close()
                NSApp.activate()
                openSettings()
            }
            .keyboardShortcut(",")
            Button("Quit Steady") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .buttonStyle(.plain)
    }
}

/// Start/stop, pause, the subject, today's total (§7.2).
private struct TimerBlock: View {
    let model: AppModel
    let workspace: Workspace
    /// The subject picked before starting; `nil` = the automatic one (§5.7).
    @State private var chosen: SubjectID?

    private var state: TimerSubject {
        TimerSubject(model: model, workspace: workspace, chosen: chosen)
    }

    private var subjects: [Subject] { state.subjects }
    private var subject: SubjectID? { state.subject }
    private var subjectExists: Bool { state.subjectExists }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            if let question = model.timerQuestion {
                TimerQuestionView(model: model, question: question)
            }
            TimerSubjectPicker(model: model, workspace: workspace, chosen: $chosen, opensOnFirstClick: true)

            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(verbatim: StudyText.clock(model.timer?.elapsed(at: context.date) ?? 0))
                        .font(SteadyFont.figure)
                        .foregroundStyle(model.timer == nil ? SteadyColor.textTertiary : SteadyColor.textPrimary)
                        .accessibilityLabel(Text(timerState(at: context.date)))
                    Text("Today: \(StudyText.duration(model.studyTimeToday(at: context.date)))")
                        .font(SteadyFont.label)
                        .foregroundStyle(SteadyColor.textSecondary)
                        .accessibilityLabel(Text(
                            "Today: \(StudyText.spokenDuration(model.studyTimeToday(at: context.date)))"))
                }
            }

            HStack(spacing: Spacing.s) {
                if let timer = model.timer {
                    Button("Stop") { model.stopTimer() }
                        .buttonStyle(.steadyPrimary)
                        .keyboardShortcut("t")
                        .disabled(!subjectExists)
                    if timer.isRunning {
                        Button("Pause") { model.pauseTimer() }
                            .buttonStyle(.steadySecondary)
                    } else {
                        Button("Resume") { model.resumeTimer() }
                            .buttonStyle(.steadySecondary)
                    }
                } else {
                    Button("Start") {
                        if let subject { model.startTimer(subject: subject) }
                    }
                    .buttonStyle(.steadyPrimary)
                    .keyboardShortcut("t")
                    .disabled(subject == nil || !subjectExists)
                }
            }
            .disabled(model.timerQuestion != nil)

            if model.timerStoppedTooShort {
                Text("Under a minute, so it wasn't saved.")
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textSecondary)
            } else if subjects.isEmpty {
                Text("Add your subjects in Steady first.")
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textSecondary)
            }
        }
        // Each time the popover opens, the automatic subject is picked afresh.
        .onAppear { chosen = nil }
    }

    private func timerState(at date: Date) -> String {
        guard let timer = model.timer else { return String(localized: "Timer stopped") }
        let time = StudyText.spokenDuration(timer.elapsed(at: date))
        return timer.isRunning
            ? String(localized: "Timer running: \(time)") : String(localized: "Timer paused: \(time)")
    }
}

/// The next three exams and up to three past exams without a grade.
private struct ExamsBlock: View {
    let model: AppModel
    let workspace: Workspace

    /// How many of each the popover lists.
    private static let limit = 3

    var body: some View {
        // Exams drop off at their time and countdowns change at midnight.
        TimelineView(.everyMinute) { context in
            let clock = SystemClock()
            let attribution = StudyAttribution(
                workspace, calendar: clock.calendar,
                extraSessions: model.timer.map { [$0.provisionalSession(at: context.date)] } ?? [])
            let upcoming = Array(ExamSchedule.upcoming(workspace, clock: clock).flatMap(\.exams).prefix(Self.limit))
            let needing = ExamSchedule.needingGrade(workspace, clock: clock)
            VStack(alignment: .leading, spacing: Spacing.m) {
                if !upcoming.isEmpty {
                    Hairline()
                    section("Next exams") {
                        ForEach(upcoming) { exam in
                            upcomingRow(exam, studied: attribution.studyTime(for: exam.id), clock: clock)
                        }
                    }
                }
                if !needing.isEmpty {
                    Hairline()
                    section("Needs a grade") {
                        ForEach(needing.prefix(Self.limit)) { gradeRow($0) }
                        if needing.count > Self.limit {
                            Text("\(needing.count - Self.limit) more in Steady")
                                .font(SteadyFont.caption)
                                .foregroundStyle(SteadyColor.textSecondary)
                        }
                    }
                }
            }
        }
    }

    private var profile: (any GradingProfile)? {
        ProfileRegistry.shipped.profile(for: workspace.profile)
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(title)
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func subjectName(_ id: SubjectID) -> String {
        workspace.subjects.first { $0.id == id }?.name ?? ""
    }

    private func upcomingRow(_ exam: Assessment, studied: TimeInterval, clock: some Clock) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: subjectName(exam.subjectID))
                    .font(SteadyFont.body)
                Group {
                    if studied >= 60 {
                        Text("\(StudyText.duration(studied)) studied")
                            .accessibilityLabel(Text("\(StudyText.spokenDuration(studied)) studied"))
                    } else {
                        Text("No study time yet")
                    }
                }
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
            }
            Spacer(minLength: Spacing.s)
            Text(verbatim: StudyText.countdown(days: clock.calendarDays(until: exam.date)))
                .font(SteadyFont.label)
                .foregroundStyle(SteadyColor.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func gradeRow(_ exam: Assessment) -> some View {
        if let profile {
            HStack(spacing: Spacing.s) {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(verbatim: subjectName(exam.subjectID))
                        .font(SteadyFont.body)
                    Text(verbatim: StudyText.day(exam.date))
                        .font(SteadyFont.caption)
                        .foregroundStyle(SteadyColor.textSecondary)
                }
                Spacer(minLength: Spacing.s)
                GradePicker(
                    label: "Grade", scale: profile.scale,
                    grade: Binding(get: { exam.grade }, set: { grade in
                        var graded = exam
                        graded.grade = grade
                        model.perform(workspace.editSaving(graded), undoManager: nil, actionName: "Enter Grade")
                    }))
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel(Text("Grade for \(subjectName(exam.subjectID)), \(StudyText.day(exam.date))"))
            }
        }
    }
}

import SteadyCore
import SwiftUI

/// What the exam views need: the data, its profile, and how to edit it.
@MainActor
struct ExamContext {
    let model: AppModel
    let workspace: Workspace
    let profile: any GradingProfile
    /// The main window's, also for edits made from a sheet (a sheet's own goes away with it).
    let undoManager: UndoManager?
    /// Opens the exam editor.
    let open: (AssessmentDraft) -> Void
    /// Which exam each study session counts toward, the running timer included (§5.6).
    let attribution: StudyAttribution

    /// The subjects still taken, by name.
    var activeSubjects: [Subject] {
        workspace.subjects.filter { !$0.isArchived }.sorted(by: Self.byName)
    }

    static func byName(_ a: Subject, _ b: Subject) -> Bool {
        a.name.localizedStandardCompare(b.name) == .orderedAscending
    }

    func subjectName(_ id: SubjectID) -> String {
        workspace.subjects.first { $0.id == id }?.name ?? ""
    }

    var canEdit: Bool { model.dataState == .ready }

    func save(_ assessment: Assessment, as actionName: LocalizedStringResource) {
        model.perform(workspace.editSaving(assessment), undoManager: undoManager, actionName: actionName)
    }

    func delete(_ id: AssessmentID) {
        model.perform(workspace.editDeleting(id), undoManager: undoManager, actionName: "Delete Exam")
    }

    /// Study time before an exam so far (§5.6).
    func studyTime(for exam: AssessmentID) -> TimeInterval {
        attribution.studyTime(for: exam)
    }

    func setOfficialGrade(_ grade: GradeValue?, for course: CourseKey) {
        model.perform(
            workspace.editSettingResult(grade, for: course), undoManager: undoManager,
            actionName: "Official Grade")
    }
}

/// ⌘N, "New Exam" in the File menu, while the main window is in front.
struct NewExamAction {
    let run: @MainActor () -> Void
}

extension FocusedValues {
    @Entry var newExam: NewExamAction?
}

/// ⌘T, "Start Timer" / "Stop Timer" in the File menu, while the main window is in front. The
/// popover has its own ⌘T: with no main window in front this one is off and lets it through.
struct TimerAction {
    let isRunning: Bool
    let run: @MainActor () -> Void
}

extension FocusedValues {
    @Entry var timerAction: TimerAction?
}

struct ExamCommands: Commands {
    @FocusedValue(\.newExam) private var newExam
    @FocusedValue(\.timerAction) private var timerAction

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Exam") { newExam?.run() }
                .keyboardShortcut("n")
                .disabled(newExam == nil)
            Divider()
            Button {
                timerAction?.run()
            } label: {
                if timerAction?.isRunning == true {
                    Text("Stop Timer")
                } else {
                    Text("Start Timer")
                }
            }
            .keyboardShortcut("t")
            .disabled(timerAction == nil)
        }
    }
}

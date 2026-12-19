import SteadyCore
import SwiftUI

/// The main window's sections (PLAN §7.3).
enum MainSection: String, CaseIterable, Identifiable {
    case upcoming
    case subjects
    case studyLog
    case insights
    /// The grading profile's report; named by the profile's UI (`ProfileUIRegistry`).
    case report

    var id: Self { self }
}

/// Where the user is within a section. An observable object, so the pages inside the split
/// view's detail column redraw when it changes (a plain `@State` binding didn't).
@MainActor
@Observable
final class MainNavigation {
    /// The subject open on the Subjects page.
    var openSubject: SubjectID?
}

/// The main window: a sidebar with the sections and one page per section. It owns the exam
/// and session editor sheets and the window's undo manager.
struct MainWindowView: View {
    let model: AppModel
    let setUp: () -> Void
    @SceneStorage("main.section") private var section = MainSection.upcoming
    @Environment(\.undoManager) private var undoManager
    @State private var draft: AssessmentDraft?
    @State private var sessionDraft: SessionDraft?
    @State private var navigation = MainNavigation()
    /// The timer subject picked in the toolbar; `nil` = the automatic one (§5.7).
    @State private var timerChoice: SubjectID?

    var body: some View {
        NavigationSplitView {
            List(selection: Binding($section)) {
                ForEach(MainSection.allCases) { item in
                    Label {
                        Text(title(of: item))
                    } icon: {
                        Image(systemName: symbol(of: item))
                    }
                    .tag(item)
                }
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 200, max: 260)
        } detail: {
            SectionPage(
                model: model, section: section, title: title(of: section), setUp: setUp,
                context: context, navigation: navigation, openSession: { sessionDraft = $0 }, newSession: newSession)
            .toolbar {
                if let workspace = model.workspace {
                    ToolbarItem(placement: .primaryAction) {
                        TimerSubjectPicker(model: model, workspace: workspace, chosen: $timerChoice)
                            .fixedSize()
                            .disabled(!model.canUseTimer || model.timerQuestion != nil)
                            .help(Text("Timer subject"))
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    TimerToolbarButton(model: model, subject: timerStartSubject)
                }
                if section == .studyLog {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            newSession()
                        } label: {
                            Label("Add Session", systemImage: "text.badge.plus")
                        }
                        .help(Text("Add Session"))
                        .disabled(context.map { !$0.canEdit || $0.activeSubjects.isEmpty } ?? true)
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        newExam()
                    } label: {
                        Label("Add Exam", systemImage: "plus")
                    }
                    .help(Text("Add Exam"))
                    .disabled(!canAddExam)
                }
            }
        }
        .frame(minWidth: 720, minHeight: 440)
        .focusedSceneValue(\.newExam, canAddExam ? NewExamAction(run: newExam) : nil)
        .focusedSceneValue(\.timerAction, timerAction)
        // Imported, restored or erased: what is open belongs to the old data.
        .onChange(of: model.dataGeneration) {
            draft = nil
            sessionDraft = nil
            timerChoice = nil
            navigation.openSubject = nil
        }
        .sheet(item: $draft) { draft in
            if let context {
                ExamEditorView(context: context, draft: draft)
            }
        }
        .sheet(item: $sessionDraft) { draft in
            if let context {
                SessionEditorView(context: context, draft: draft)
            }
        }
    }

    /// ⌘T: stop the timer, or start it with the toolbar's subject (§5.7).
    private var timerAction: TimerAction? {
        guard model.canUseTimer, model.timerQuestion == nil else { return nil }
        if model.timer != nil {
            return TimerAction(isRunning: true) { model.stopTimer() }
        }
        guard let subject = timerStartSubject else { return nil }
        return TimerAction(isRunning: false) { model.startTimer(subject: subject) }
    }

    /// The subject the timer would start with: the one picked in the toolbar, else the automatic one.
    private var timerStartSubject: SubjectID? {
        guard let workspace = model.workspace else { return nil }
        return TimerSubject(model: model, workspace: workspace, chosen: timerChoice).startable
    }

    private func newSession() {
        guard let context, context.canEdit else { return }
        sessionDraft = SessionDraft.new(for: context)
    }

    private var context: ExamContext? {
        guard let workspace = model.workspace,
            let profile = ProfileRegistry.shipped.profile(for: workspace.profile)
        else { return nil }
        let now = model.clock.now
        let attribution = StudyAttribution(
            workspace, calendar: model.clock.calendar,
            extraSessions: model.timer.map { [$0.provisionalSession(at: now)] } ?? [])
        return ExamContext(
            model: model, workspace: workspace, profile: profile, undoManager: undoManager,
            open: { draft = $0 }, attribution: attribution)
    }

    private var canAddExam: Bool {
        model.dataState == .ready && context?.activeSubjects.isEmpty == false
    }

    /// The new exam is for the subject on screen, else the first by name.
    private func newExam() {
        guard canAddExam, let context else { return }
        let shown = section == .subjects ? navigation.openSubject : nil
        guard let subject = shown ?? context.activeSubjects.first?.id else { return }
        draft = AssessmentDraft(subjectID: subject, profile: context.profile, clock: SystemClock())
    }

    private var profileUI: (any ProfileUI)? {
        ProfileUIRegistry.ui(for: model.workspace?.profile)
    }

    private func title(of section: MainSection) -> LocalizedStringResource {
        switch section {
        case .upcoming: "Upcoming"
        case .subjects: "Subjects"
        case .studyLog: "Study Log"
        case .insights: "Insights"
        case .report: profileUI?.reportTitle ?? "Report"
        }
    }

    private func symbol(of section: MainSection) -> String {
        switch section {
        case .upcoming: "calendar"
        case .subjects: "books.vertical"
        case .studyLog: "clock"
        case .insights: "chart.dots.scatter"
        case .report: profileUI?.reportSymbol ?? "doc.text"
        }
    }
}

/// One section's page: data notices and the timer's question on top, then the content.
private struct SectionPage: View {
    let model: AppModel
    let section: MainSection
    let title: LocalizedStringResource
    let setUp: () -> Void
    let context: ExamContext?
    let navigation: MainNavigation
    let openSession: (SessionDraft) -> Void
    let newSession: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            notices
            if let question = model.timerQuestion {
                TimerQuestionView(model: model, question: question)
                    .padding(.horizontal, Spacing.xl)
                    .padding(.vertical, Spacing.s)
            }
            if model.dataState == .notSetUp {
                notSetUp
            } else if model.dataState == .loading {
                Color.clear
            } else if model.dataState != .ready {
                DataProblemView(model: model)
            } else if let context, section == .upcoming {
                UpcomingView(context: context)
            } else if let context, section == .subjects, !context.workspace.subjects.isEmpty {
                SubjectsView(context: context, navigation: navigation)
            } else if let context, section == .studyLog {
                StudyLogView(context: context, openSession: openSession, newSession: newSession)
            } else if let context, section == .insights {
                InsightsView(context: context)
            } else if let context, section == .report {
                ReportView(context: context)
            } else {
                emptyState
            }
        }
        .background(SteadyColor.canvas)
        // The section's name is the window title, shown in the toolbar (standard on macOS).
        .navigationTitle(Text(title))
    }

    @ViewBuilder private var notices: some View {
        if model.saveFailed {
            NoticeBar(message: "Steady couldn't save your latest changes. It tries again with your next change.")
        }
    }

    private var notSetUp: some View {
        EmptyStateView(
            title: "Steady isn't set up yet.",
            message: "Choose your courses, and your exams and grades have a place to go.",
            systemImage: "graduationcap"
        ) {
            Button("Set Up Steady…", action: setUp)
                .buttonStyle(.steadyPrimary)
        }
    }

    @ViewBuilder private var emptyState: some View {
        switch section {
        case .upcoming:
            EmptyStateView(
                title: "No exams yet",
                message: "Exams you add show up here, with a countdown and the time you studied for them.",
                systemImage: "calendar")
        case .subjects:
            EmptyStateView(
                title: "No subjects yet",
                message: "Your subjects show up here, with their grades and your study time.",
                systemImage: "books.vertical")
        case .studyLog:
            EmptyStateView(
                title: "No study sessions yet",
                message: "Time you study with the timer, or add by hand, shows up here by day.",
                systemImage: "clock")
        case .insights:
            EmptyStateView(
                title: "Not enough data yet",
                message: "After a few graded exams, this shows how your study time and your results went together.",
                systemImage: "chart.dots.scatter")
        case .report:
            EmptyStateView(
                title: "Nothing to calculate yet",
                message: "Once your courses and grades are in, your result is calculated here.",
                systemImage: "doc.text")
        }
    }
}

/// Starts the timer with the subject picked next to it (§5.7), or stops it (§7.3 Upcoming toolbar).
private struct TimerToolbarButton: View {
    let model: AppModel
    let subject: SubjectID?

    var body: some View {
        if model.timer != nil {
            Button {
                model.stopTimer()
            } label: {
                Label("Stop Timer", systemImage: "stop.circle")
            }
            .help(Text("Stop Timer"))
            .disabled(!model.canUseTimer || model.timerQuestion != nil)
        } else {
            Button {
                if let subject { model.startTimer(subject: subject) }
            } label: {
                Label("Start Timer", systemImage: "play.circle")
            }
            .help(subject == nil ? Text("Choose a subject to start the timer.") : Text("Start Timer"))
            .disabled(!model.canUseTimer || subject == nil)
        }
    }
}

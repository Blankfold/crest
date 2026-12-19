import AppKit
import Observation
import os
import SteadyCore

/// The onboarding state (§7.1). Step order and blocking live in `OnboardingFlow`; the setup is
/// a draft workspace that is only stored when the user finishes.
@MainActor
@Observable
final class OnboardingModel {
    private(set) var flow: OnboardingFlow
    var language = LanguageSwitch.current
    var profileID: String
    var draft: Workspace?
    var reminderEnabled = false
    var reminderMinutes = AppPreferences.defaultReminderMinutes
    var launchAtLogin = true
    /// Shown above the buttons when storing, restoring or relaunching failed.
    private(set) var errorMessage: LocalizedStringResource?
    private(set) var isWorking = false

    let registry = ProfileRegistry.shipped

    @ObservationIgnored private let appModel: AppModel
    @ObservationIgnored private let onFinished: () -> Void
    @ObservationIgnored private let clock = SystemClock()
    @ObservationIgnored private let logger = Logger(subsystem: "app.blankfold.steady", category: "setup")

    init(appModel: AppModel, onFinished: @escaping () -> Void) {
        self.appModel = appModel
        self.onFinished = onFinished
        flow = OnboardingFlow(languageChosen: UserDefaults.standard.bool(forKey: AppPreferences.languageChosen))
        profileID = ProfileRegistry.shipped.profiles[0].descriptor.id
    }

    var profile: any GradingProfile {
        registry.profiles.first { $0.descriptor.id == profileID } ?? registry.profiles[0]
    }

    var issues: [SetupIssue] {
        draft.map { profile.setupIssues($0) } ?? []
    }

    var canContinue: Bool { !isWorking && flow.canContinue(issues: issues) }

    /// A backup to offer when the data file went missing.
    var backup: BackupFile? { appModel.latestBackup }

    /// Set up by other means (an import or restore in Settings).
    var isSetUp: Bool { appModel.dataState == .ready }

    func dismiss() { onFinished() }

    var needsRelaunch: Bool { language != LanguageSwitch.current }

    func back() {
        errorMessage = nil
        flow.back()
    }

    func proceed() async {
        errorMessage = nil
        switch flow.step {
        case .language:
            await confirmLanguage()
        case .profile:
            prepareDraft()
            flow.advance()
        case .setup, .exams, .notifications:
            flow.advance(issues: issues)
        case .launchAtLogin:
            await finish()
        }
    }

    func restoreBackup() async {
        guard let backup else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await appModel.restore(backup)
            UserDefaults.standard.set(true, forKey: AppPreferences.onboardingDone)
            onFinished()
        } catch {
            logger.error("Restoring a backup failed: \(error.localizedDescription, privacy: .private)")
            errorMessage = "Steady couldn't restore that backup."
        }
    }

    // MARK: Exams

    /// The subjects with a course, for the quick add.
    var examSubjects: [Subject] {
        guard let draft else { return [] }
        let enrolled = Set(draft.enrollments.map(\.subjectID))
        return draft.subjects
            .filter { enrolled.contains($0.id) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Kinds of graded work during the course, not the final exams.
    var examKinds: [AssessmentKind] {
        profile.assessmentKinds.filter { !$0.isFinalExam }
    }

    var exams: [Assessment] {
        let ids = Set(examSubjects.map(\.id))
        return draft?.assessments.filter { ids.contains($0.subjectID) } ?? []
    }

    func addExam() {
        guard let subject = examSubjects.first, let kind = examKinds.first else { return }
        let inAWeek = clock.calendar.date(byAdding: .day, value: 7, to: clock.now) ?? clock.now
        draft?.assessments.append(Assessment(
            subjectID: subject.id, kindKey: kind.key, date: clock.calendar.noon(of: inAWeek),
            isStudyTarget: kind.isStudyTarget))
    }

    func updateExam(_ exam: Assessment) {
        guard let index = draft?.assessments.firstIndex(where: { $0.id == exam.id }) else { return }
        var exam = exam
        exam.date = clock.calendar.noon(of: exam.date)
        exam.isStudyTarget = profile.assessmentKind(exam.kindKey)?.isStudyTarget ?? exam.isStudyTarget
        draft?.assessments[index] = exam
    }

    func removeExam(_ id: AssessmentID) {
        draft?.assessments.removeAll { $0.id == id }
    }

    // MARK: Private

    private func confirmLanguage() async {
        let relaunches = needsRelaunch
        LanguageSwitch.save(language)
        UserDefaults.standard.set(true, forKey: AppPreferences.languageChosen)
        guard relaunches else {
            flow.advance()
            return
        }
        isWorking = true
        do {
            try await LanguageSwitch.relaunch()
        } catch {
            isWorking = false
            logger.error("Relaunch failed: \(error.localizedDescription, privacy: .private)")
            errorMessage = "Steady couldn't relaunch itself. Quit it and open it again."
        }
    }

    private func prepareDraft() {
        if let draft, profile.matches(draft.profile) { return }
        draft = profile.makeSetupWorkspace(trackingStartedAt: clock.now, calendar: clock.calendar)
    }

    private func finish() async {
        guard var setup = draft else { return }
        isWorking = true
        defer { isWorking = false }
        // Exams typed in for a subject that was unticked afterwards go with it.
        let enrolled = Set(setup.enrollments.map(\.subjectID))
        setup.assessments.removeAll { !enrolled.contains($0.subjectID) }
        setup.trackingStartedAt = clock.now
        var workspace = setup
        profile.applySetup(setup, to: &workspace)
        do {
            try await appModel.create(workspace)
        } catch {
            logger.error("Storing the setup failed: \(error.localizedDescription, privacy: .private)")
            errorMessage = "Steady couldn't save your setup. Try again."
            return
        }
        let defaults = UserDefaults.standard
        defaults.set(reminderEnabled, forKey: AppPreferences.reminderEnabled)
        defaults.set(reminderMinutes, forKey: AppPreferences.reminderMinutes)
        defaults.set(true, forKey: AppPreferences.onboardingDone)
        if launchAtLogin { registerLoginItem() }
        onFinished()
    }

    private func registerLoginItem() {
        do {
            try LoginItem.set(true)
            if LoginItem.needsApproval {
                tellAboutLoginItem(String(localized: "To open Steady at login, allow it in System Settings under Login Items."))
            }
        } catch {
            logger.error("Login item registration failed: \(error.localizedDescription, privacy: .private)")
            tellAboutLoginItem(String(localized: "Steady couldn't set itself to open at login. You can try again in Settings."))
        }
    }

    private func tellAboutLoginItem(_ message: String) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Open at login")
        alert.informativeText = message
        alert.addButton(withTitle: String(localized: "OK"))
        alert.runModal()
    }
}

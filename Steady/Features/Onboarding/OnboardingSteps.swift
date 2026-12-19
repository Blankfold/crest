import AppKit
import SteadyCore
import SwiftUI

/// A line of explanation under a step's controls.
struct StepNote: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(SteadyFont.label)
            .foregroundStyle(SteadyColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct LanguageStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            if let backup = model.backup {
                BackupOffer(model: model, backup: backup)
            }
            Picker("Language", selection: $model.language) {
                ForEach(AppLanguage.allCases) { language in
                    Text(verbatim: language.nativeName).tag(language)
                }
            }
            .pickerStyle(.radioGroup)
            .labelsHidden()
            if model.needsRelaunch {
                StepNote(model.draft == nil
                    ? "Steady relaunches to switch languages."
                    : "Steady relaunches to switch languages, and setup starts over.")
            }
        }
    }
}

/// Shown when there is no data file but there are backups (§4.3).
struct BackupOffer: View {
    let model: OnboardingModel
    let backup: BackupFile

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Steady found a backup from \(backup.date.formatted(date: .long, time: .shortened)).")
            StepNote("Restore it to get your data back, or continue to start over. If you start over, newer backups eventually replace it.")
            Button("Restore Backup") {
                Task { await model.restoreBackup() }
            }
            .disabled(model.isWorking)
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SteadyColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}

struct ProfileStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            if let backup = model.backup {
                BackupOffer(model: model, backup: backup)
            }
            Picker("Your qualification", selection: $model.profileID) {
                ForEach(model.registry.profiles, id: \.descriptor.id) { profile in
                    Text(profile.descriptor.name).tag(profile.descriptor.id)
                }
            }
            .pickerStyle(.radioGroup)
            .labelsHidden()
            StepNote("More school types and grading systems come later.")
        }
    }
}

struct SetupStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        if let draft = Binding($model.draft), let ui = ProfileUIRegistry.ui(for: model.draft?.profile) {
            ui.setupView(workspace: draft)
        }
    }
}

struct ExamsStep: View {
    let model: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            StepNote("Optional: add the exams you already know about. You can add more at any time.")
            ForEach(model.exams) { exam in
                row(exam)
            }
            Button {
                model.addExam()
            } label: {
                Label("Add Exam", systemImage: "plus")
            }
            .disabled(model.examSubjects.isEmpty)
            if model.examSubjects.isEmpty {
                StepNote("Choose your courses first.")
            }
        }
    }

    private func row(_ exam: Assessment) -> some View {
        let binding = Binding(get: { exam }, set: { model.updateExam($0) })
        return HStack(spacing: Spacing.s) {
            Picker("Subject", selection: binding.subjectID) {
                ForEach(model.examSubjects) { subject in
                    Text(verbatim: subject.name).tag(subject.id)
                }
            }
            Picker("Kind", selection: binding.kindKey) {
                ForEach(model.examKinds, id: \.key) { kind in
                    Text(kind.name).tag(kind.key)
                }
            }
            DateField(label: "Date", date: binding.date)
            Button {
                model.removeExam(exam.id)
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Remove exam"))
        }
        .labelsHidden()
    }
}

struct NotificationsStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        ReminderControls(isOn: $model.reminderEnabled, minutes: $model.reminderMinutes)
    }
}

/// The reminder toggle and time (D-45), in onboarding and Settings. Switching it on asks
/// macOS for permission right away, so a refusal shows here and not later as a silent no-show.
struct ReminderControls: View {
    @Binding var isOn: Bool
    @Binding var minutes: Int
    @State private var access = NotificationAccess.undecided

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Toggle("Remind me the evening before an exam", isOn: $isOn)
                .toggleStyle(.switch)
            DatePicker(
                "Time",
                selection: Binding(
                    get: { AppPreferences.date(minutes: minutes) },
                    set: { minutes = AppPreferences.minutes(of: $0) }),
                displayedComponents: .hourAndMinute)
            .fixedSize()
            .disabled(!isOn)
            StepNote("One notification the evening before each exam, nothing else.")
            if isOn, access == .denied {
                blockedNote("Notifications are turned off for Steady, so no reminder will arrive. You can allow them in System Settings.")
            } else if isOn, access == .unavailable {
                blockedNote("macOS didn't let Steady ask for permission to send notifications, so no reminder will arrive.")
            }
        }
        .task { await refreshAccess() }
        .onChange(of: isOn) {
            Task { await refreshAccess() }
        }
        // Back from System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await refreshAccess() }
        }
    }

    /// With the reminder on, asking again is how a refusal shows; once macOS has an answer it
    /// only reports it, without a second prompt.
    private func refreshAccess() async {
        access = isOn ? await ReminderAccess.request() : await ReminderAccess.current()
    }

    private func blockedNote(_ message: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            StepNote(message)
            Button("Open System Settings") {
                ReminderAccess.openSystemSettings()
            }
            .buttonStyle(.steadySecondary)
        }
    }
}

struct LoginStep: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Toggle("Open Steady when you log in", isOn: $model.launchAtLogin)
                .toggleStyle(.switch)
            StepNote("Steady lives in the menu bar, so your next exam stays in view. You can change this in Settings.")
        }
    }
}

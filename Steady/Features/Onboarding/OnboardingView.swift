import SteadyCore
import SwiftUI

/// The onboarding window's content: a title, the current step and Back / Continue.
struct OnboardingView: View {
    @Bindable var model: OnboardingModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Hairline()
            ScrollView {
                step
                    .padding(Spacing.xl)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if model.flow.step == .setup {
                SetupIssuesView(issues: model.issues, subjects: model.draft?.subjects ?? [])
            }
            Hairline()
            footer
        }
        .background(SteadyColor.canvas)
        .foregroundStyle(SteadyColor.textPrimary)
        // Data imported or restored in Settings meanwhile: nothing left to set up.
        .onChange(of: model.isSetUp) { _, isSetUp in
            if isSetUp { model.dismiss() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Step \(model.flow.step.rawValue + 1) of \(OnboardingFlow.Step.allCases.count)")
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
            Text(title)
                .font(SteadyFont.pageTitle)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.l)
    }

    private var title: LocalizedStringKey {
        switch model.flow.step {
        case .language: "Language"
        case .profile: "Your qualification"
        case .setup: "Your courses"
        case .exams: "Your next exams"
        case .notifications: "Reminders"
        case .launchAtLogin: "Open at login"
        }
    }

    @ViewBuilder private var step: some View {
        switch model.flow.step {
        case .language: LanguageStep(model: model)
        case .profile: ProfileStep(model: model)
        case .setup: SetupStep(model: model)
        case .exams: ExamsStep(model: model)
        case .notifications: NotificationsStep(model: model)
        case .launchAtLogin: LoginStep(model: model)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            if let error = model.errorMessage {
                Label {
                    Text(error)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
                .font(SteadyFont.label)
            }
            HStack {
                if !model.flow.isFirst {
                    Button("Back") { model.back() }
                        .buttonStyle(.steadySecondary)
                        .disabled(model.isWorking)
                }
                Spacer()
                Button {
                    Task { await model.proceed() }
                } label: {
                    Text(model.flow.isLast ? "Finish" : "Continue")
                }
                .buttonStyle(.steadyPrimary)
                .keyboardShortcut(.defaultAction)
                .disabled(!model.canContinue)
            }
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.m)
    }
}

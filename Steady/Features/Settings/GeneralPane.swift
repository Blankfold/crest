import os
import SteadyCore
import SwiftUI

/// Language (with relaunch, R-UI-1) and launch at login.
struct GeneralPane: View {
    @State private var language = LanguageSwitch.current
    @State private var confirmsRelaunch = false
    @State private var launchAtLogin = LoginItem.isOn
    @State private var loginNote: LocalizedStringKey?

    var body: some View {
        Form {
            Picker("Language", selection: $language) {
                ForEach(AppLanguage.allCases) { language in
                    Text(verbatim: language.nativeName).tag(language)
                }
            }
            .onChange(of: language) { _, new in
                confirmsRelaunch = new != LanguageSwitch.current
            }

            Toggle("Open Steady when you log in", isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
            if let loginNote {
                HStack {
                    Text(loginNote)
                        .font(SteadyFont.caption)
                        .foregroundStyle(SteadyColor.textSecondary)
                    Spacer()
                    Button("Open Login Items") { LoginItem.openSystemSettings() }
                        .controlSize(.small)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { refreshLoginState() }
        .alert("Relaunch Steady to change the language?", isPresented: $confirmsRelaunch) {
            Button("Relaunch") { relaunch() }
            Button("Cancel", role: .cancel) { language = LanguageSwitch.current }
        }
    }

    private func relaunch() {
        let previous = LanguageSwitch.current
        LanguageSwitch.save(language)
        Task {
            do {
                try await LanguageSwitch.relaunch()
            } catch {
                LanguageSwitch.save(previous)
                language = previous
            }
        }
    }

    private func setLaunchAtLogin(_ isOn: Bool) {
        do {
            try LoginItem.set(isOn)
            loginNote = nil
        } catch {
            Logger(subsystem: "app.blankfold.steady", category: "setup")
                .error("Changing the login item failed: \(error.localizedDescription, privacy: .private)")
            loginNote = "Steady couldn't change this setting."
        }
        refreshLoginState()
    }

    private func refreshLoginState() {
        launchAtLogin = LoginItem.isOn
        if LoginItem.needsApproval {
            loginNote = "To open Steady at login, allow it in System Settings under Login Items."
        }
    }
}

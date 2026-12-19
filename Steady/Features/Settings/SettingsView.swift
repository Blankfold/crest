import AppKit
import SwiftUI

/// The Settings scene (PLAN §7.3).
struct SettingsView: View {
    let model: AppModel
    let setUp: () -> Void

    var body: some View {
        TabView {
            GeneralPane()
                .tabItem { Label("General", systemImage: "gearshape") }
            MenuBarPane()
                .tabItem { Label("Menu Bar", systemImage: "menubar.rectangle") }
            NotificationsPane()
                .tabItem { Label("Notifications", systemImage: "bell") }
            ProfilePane(model: model, setUp: setUp)
                .tabItem { Label("Profile", systemImage: "person.text.rectangle") }
            DataPane(model: model, setUp: setUp)
                .tabItem { Label("Data", systemImage: "externaldrive") }
            AboutPane()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
    }
}

/// The width of the simple panes.
private let paneWidth: CGFloat = 460

private struct AboutPane: View {
    /// The only web address in Steady (CLAUDE.md): opened in the browser, never fetched.
    private static let releasesPage = URL(string: "https://github.com/blankfold/steady/releases/latest")!

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return String(localized: "Version \(short) (\(build))")
    }

    var body: some View {
        VStack(spacing: Spacing.m) {
            Text("Steady")
                .font(SteadyFont.pageTitle)
                .foregroundStyle(SteadyColor.textPrimary)
            Text(verbatim: version)
                .font(SteadyFont.label)
                .foregroundStyle(SteadyColor.textSecondary)
            Hairline()
                .padding(.vertical, Spacing.xs)
            Button("Check for Updates…") {
                NSWorkspace.shared.open(Self.releasesPage)
            }
            Text("Opens the releases page in your browser. Steady itself never goes online.")
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(Spacing.xl)
        .frame(width: paneWidth)
    }
}

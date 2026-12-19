import AppKit
import SwiftUI

/// Owns the app model, the menu bar item and the onboarding window, and handles launch and quit.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private lazy var onboarding = OnboardingWindowController(appModel: model)
    private var statusItem: StatusItemController?
    private lazy var reminders = ReminderService(model: model)

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = StatusItemController(model: model) { [weak self] in self?.showOnboarding() }
        reminders.start()
        Task {
            await model.load()
            if model.dataState == .notSetUp { showOnboarding() }
        }
    }

    /// The app lives in the menu bar; closing its windows doesn't quit it.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func showOnboarding() {
        onboarding.show()
    }

    /// Saves pending edits before quitting (PLAN §4.2: "immediately on quit"). If that fails,
    /// the user decides: quitting loses the latest edits.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task {
            do {
                try await model.saveBeforeQuit()
                sender.reply(toApplicationShouldTerminate: true)
            } catch {
                sender.reply(toApplicationShouldTerminate: confirmQuitWithoutSaving())
            }
        }
        return .terminateLater
    }

    private func confirmQuitWithoutSaving() -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "Steady couldn't save your latest changes.")
        alert.informativeText = String(localized: "If you quit now, they will be lost.")
        alert.addButton(withTitle: String(localized: "Don't Quit"))
        alert.addButton(withTitle: String(localized: "Quit Anyway"))
        NSApp.activate()
        return alert.runModal() == .alertSecondButtonReturn
    }
}

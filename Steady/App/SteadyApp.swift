import SwiftUI

/// Window scene id for the main window.
enum SceneID {
    static let main = "main"
}

/// The windows. The menu bar item is the app delegate's (`StatusItemController`).
@main
struct SteadyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Never in the menu bar. SwiftUI opens the first scene's window at launch unless that
        // scene is a menu bar one, and Steady starts without a window (D-25).
        MenuBarExtra("Steady", isInserted: .constant(false)) {}

        Window("Steady", id: SceneID.main) {
            MainWindowView(model: appDelegate.model, setUp: appDelegate.showOnboarding)
                .modifier(DockIconWhileOpen())
        }
        .defaultSize(width: 900, height: 600)
        .commands { ExamCommands() }

        Settings {
            SettingsView(model: appDelegate.model, setUp: appDelegate.showOnboarding)
        }
    }
}

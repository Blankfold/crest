import AppKit
import SwiftUI

/// The dedicated onboarding window (§7.1). An AppKit window, so the app delegate can open it
/// at launch. Closing it keeps what was entered until the app quits or setup is finished.
@MainActor
final class OnboardingWindowController: NSObject, NSWindowDelegate {
    private let appModel: AppModel
    private var window: NSWindow?
    /// Open (possibly minimised): counted once for the Dock icon.
    private var isOpen = false

    init(appModel: AppModel) {
        self.appModel = appModel
    }

    func show() {
        guard appModel.dataState == .notSetUp else { return }
        let window = self.window ?? makeWindow()
        self.window = window
        // D-25: a Dock icon while the window is open, so it can't get lost.
        if !isOpen {
            isOpen = true
            ActivationPolicy.windowOpened()
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    private func makeWindow() -> NSWindow {
        let model = OnboardingModel(appModel: appModel) { [weak self] in self?.finish() }
        let content = NSHostingController(rootView: OnboardingView(model: model))
        content.sizingOptions = []
        let window = NSWindow(contentViewController: content)
        window.title = String(localized: "Set Up Steady")
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 660, height: 700))
        window.contentMinSize = NSSize(width: 620, height: 560)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.delegate = self
        window.center()
        return window
    }

    private func finish() {
        window?.close()
        window = nil
    }

    func windowWillClose(_ notification: Notification) {
        guard isOpen else { return }
        isOpen = false
        ActivationPolicy.windowClosed()
    }
}

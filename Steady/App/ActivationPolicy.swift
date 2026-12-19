import AppKit
import SwiftUI

/// D-25: the app is a menu bar app (`LSUIElement`, policy `.accessory`). While the main
/// window is open the policy is `.regular`, so the Dock icon and the app menu show up.
@MainActor
enum ActivationPolicy {
    private static var openWindows = 0

    static func windowOpened() {
        openWindows += 1
        NSApp.setActivationPolicy(.regular)
    }

    static func windowClosed() {
        openWindows = max(0, openWindows - 1)
        if openWindows == 0 {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}

struct DockIconWhileOpen: ViewModifier {
    func body(content: Content) -> some View {
        content
            .onAppear { ActivationPolicy.windowOpened() }
            .onDisappear { ActivationPolicy.windowClosed() }
    }
}

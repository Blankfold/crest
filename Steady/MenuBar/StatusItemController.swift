import AppKit
import Observation
import SteadyCore
import SwiftUI

/// The menu bar item and its popover (§7.2). Our own `NSStatusItem` rather than
/// `MenuBarExtra`, which ignores right clicks: here a left and a right click do the same.
///
/// The label (`MenuBarLabel` in Core) is redrawn when the data or the timer changes, at the
/// moment it changes by itself (next minute while timing, an exam's drop-off, midnight), on
/// day change, wake and time zone change, and when its mode changes in Settings.
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let model: AppModel
    /// Watches for clicks in other apps while the popover is open.
    private var outsideClicks: Any?
    private var nextChange: Timer?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    init(model: AppModel, setUp: @escaping () -> Void) {
        self.model = model
        super.init()
        let content = NSHostingController(rootView: MenuBarPopover(model: model, setUp: setUp) { [weak self] in
            self?.popover.performClose(nil)
        })
        content.sizingOptions = [.preferredContentSize]
        popover.contentViewController = content
        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self

        item.button?.imagePosition = .imageLeading
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        observeModel()
        observeSystem()
        AppActivation.start()
    }

    // MARK: Label

    /// Redraws now and again whenever something the label reads changes.
    private func observeModel() {
        withObservationTracking {
            refresh()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeModel() }
        }
    }

    private func observeSystem() {
        let center = NotificationCenter.default
        let workspace = NSWorkspace.shared.notificationCenter
        let events: [(NotificationCenter, Notification.Name)] = [
            (center, .NSCalendarDayChanged), (center, .NSSystemTimeZoneDidChange),
            (center, UserDefaults.didChangeNotification), (workspace, NSWorkspace.didWakeNotification),
        ]
        for (center, name) in events {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    if name == NSWorkspace.didWakeNotification { self?.model.checkTimer() }
                    self?.refresh()
                }
            }
            observers.append((center, token))
        }
    }

    private func refresh() {
        let clock = SystemClock()
        let workspace = model.dataState == .ready ? model.workspace : nil
        let label = MenuBarLabel(workspace: workspace, timer: model.timer, clock: clock)
        render(label)
        schedule(MenuBarLabel.nextChange(workspace: workspace, timer: model.timer, clock: clock))
    }

    private func render(_ label: MenuBarLabel) {
        guard let button = item.button else { return }
        let short = UserDefaults.standard.bool(forKey: AppPreferences.menuBarShort)
        if let text = label.text(short: short, strings: .current) {
            button.image = nil
            button.attributedTitle = Self.attributed(text)
        } else {
            button.attributedTitle = NSAttributedString()
            button.image = NSImage(named: "MenuBarIcon")  // a template image
        }
        button.setAccessibilityLabel(Self.spoken(label))
    }

    /// Digits that don't jump; the running mark filled with the accent (D-41).
    private static func attributed(_ text: String) -> NSAttributedString {
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        let result = NSMutableAttributedString(string: text, attributes: [.font: font])
        if text.hasPrefix(MenuBarLabel.runningMark), let accent = NSColor(named: "AccentColor") {
            result.addAttribute(
                .foregroundColor, value: accent,
                range: NSRange(text.startIndex..<text.index(after: text.startIndex), in: text))
        }
        return result
    }

    /// What VoiceOver reads for the item.
    private static func spoken(_ label: MenuBarLabel) -> String {
        switch label {
        case .icon:
            return String(localized: "Steady")
        case .exam(let name, let days):
            return String(localized: "Steady, next exam: \(name), \(StudyText.countdown(days: days))")
        case .timer(let name, let minutes, let isPaused):
            let time = StudyText.spokenDuration(TimeInterval(minutes * 60))
            return isPaused
                ? String(localized: "Steady, timer paused: \(time), \(name)")
                : String(localized: "Steady, timer running: \(time), \(name)")
        }
    }

    private func schedule(_ date: Date?) {
        nextChange?.invalidate()
        nextChange = nil
        guard let date else { return }
        let timer = Timer(fire: date, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        nextChange = timer
    }

    // MARK: Popover

    @objc private func toggle() {
        guard let button = item.button else { return }
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        model.checkTimer()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        // The keyboard only reaches an active app. Activating would also bring an open window
        // in front of other apps, so only do it when there is none.
        if !NSApp.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) {
            NSApp.activate()
        }
        popover.contentViewController?.view.window?.makeKey()
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.clickedElsewhere() }
        }
        // After the click has finished, or it would clear the highlight again.
        Task { button.highlight(true) }
    }

    private func clickedElsewhere() {
        // A click on the item itself is `toggle`'s: closing here would let it open again.
        if let frame = item.button?.window?.frame, frame.contains(NSEvent.mouseLocation) { return }
        popover.performClose(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        item.button?.highlight(false)
    }
}

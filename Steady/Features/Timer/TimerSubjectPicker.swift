import AppKit
import SteadyCore
import SwiftUI

/// The timer's subject: the running timer's, else the one picked, else the automatic one (§5.7).
@MainActor
struct TimerSubject {
    let model: AppModel
    let workspace: Workspace
    /// The subject picked before starting; `nil` = the automatic one.
    let chosen: SubjectID?

    /// Subjects that can be picked, by name.
    var subjects: [Subject] {
        workspace.subjects.filter { !$0.isArchived }.sorted(by: ExamContext.byName)
    }

    var suggested: SubjectID? {
        TimerAssignment.suggestedSubject(workspace, clock: model.clock)
    }

    /// The timer's subject, else the one it would start with.
    var subject: SubjectID? {
        model.timer?.subjectID ?? chosen ?? suggested
    }

    var subjectExists: Bool {
        workspace.subjects.contains { $0.id == subject }
    }

    /// The subject a start would use, if it can start.
    var startable: SubjectID? {
        subjectExists ? subject : nil
    }

    /// The menu's entries, in order: a placeholder while no subject fits, the subjects by name,
    /// and an archived subject while its timer runs.
    var options: [TimerSubjectOption] {
        var result: [TimerSubjectOption] = []
        if !subjectExists {
            result.append(TimerSubjectOption(id: nil, title: String(localized: "Choose a subject")))
        }
        let subjects = subjects
        result += subjects.map { TimerSubjectOption(id: $0.id, title: $0.name) }
        if let id = model.timer?.subjectID, !subjects.contains(where: { $0.id == id }),
            let archived = workspace.subjects.first(where: { $0.id == id }) {
            result.append(TimerSubjectOption(id: id, title: archived.name))
        }
        return result
    }
}

struct TimerSubjectOption: Equatable {
    /// `nil` for the "Choose a subject" placeholder.
    let id: SubjectID?
    let title: String
}

/// The subject menu shown with the timer, in the menu bar popover and the main window's toolbar.
/// Picking a subject while the timer runs moves the timer to it.
struct TimerSubjectPicker: View {
    let model: AppModel
    let workspace: Workspace
    @Binding var chosen: SubjectID?
    /// Opens on the first click even while Steady isn't the active app. The popover shows
    /// without activating Steady when a window is open, and a SwiftUI menu picker would then
    /// take one click to activate and another to open.
    var opensOnFirstClick = false

    private var state: TimerSubject {
        TimerSubject(model: model, workspace: workspace, chosen: chosen)
    }

    var body: some View {
        let state = state
        Group {
            if opensOnFirstClick {
                FirstClickPopUp(options: state.options, selection: state.startable, pick: pick)
            } else {
                Picker("Subject", selection: selection) {
                    ForEach(Array(state.options.enumerated()), id: \.offset) { _, option in
                        // In the toolbar pill the placeholder sat tight on the left edge; the pill
                        // draws the title itself, so a thin space moves it, not padding.
                        Text(verbatim: option.id == nil ? "\u{2009}" + option.title : option.title)
                            .tag(option.id)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }
        }
        .disabled(state.subjects.isEmpty)
    }

    private var selection: Binding<SubjectID?> {
        Binding(get: { state.startable }, set: { new in new.map(pick) })
    }

    private func pick(_ subject: SubjectID) {
        if model.timer != nil {
            model.changeTimerSubject(to: subject)
        } else {
            chosen = subject
        }
    }
}

/// Whether Steady has finished becoming the active app. `NSApp.isActive` turns true while
/// the popover opens, before macOS has activated Steady, so it can't tell.
@MainActor
enum AppActivation {
    private(set) static var isActive = false
    private static var observers: [NSObjectProtocol] = []

    /// Call once at launch.
    static func start() {
        guard observers.isEmpty else { return }
        isActive = NSApp.isActive
        let center = NotificationCenter.default
        for (name, active) in [
            (NSApplication.didBecomeActiveNotification, true), (NSApplication.didResignActiveNotification, false),
        ] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { isActive = active }
            })
        }
    }
}

/// An AppKit pop-up button that takes the first click into an inactive app.
private struct FirstClickPopUp: NSViewRepresentable {
    let options: [TimerSubjectOption]
    let selection: SubjectID?
    let pick: (SubjectID) -> Void

    /// A click into the inactive app also activates it, and the activation, finishing a moment
    /// later, closes a menu opened at once. So the menu waits for the activation.
    final class Button: NSPopUpButton {
        private var activation: NSObjectProtocol?

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            guard !AppActivation.isActive else {
                super.mouseDown(with: event)
                return
            }
            guard activation == nil else { return }
            activation = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { [weak self] _ in
                // After the activation has been handled everywhere, or it still closes the menu.
                Task { @MainActor in self?.openAfterActivation() }
            }
            NSApp.activate()
            // Should the activation not come, open anyway rather than ignore the click.
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(500))
                self?.openAfterActivation()
            }
        }

        private func openAfterActivation() {
            guard let activation else { return }
            NotificationCenter.default.removeObserver(activation)
            self.activation = nil
            guard let window, window.isVisible, isEnabled else { return }
            window.makeKey()
            performClick(nil)
        }
    }

    final class Coordinator: NSObject {
        var parent: FirstClickPopUp
        var shown: [TimerSubjectOption] = []

        init(_ parent: FirstClickPopUp) { self.parent = parent }

        @MainActor @objc func picked(_ sender: NSPopUpButton) {
            let index = sender.indexOfSelectedItem
            guard shown.indices.contains(index), let id = shown[index].id else { return }
            parent.pick(id)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> Button {
        let button = Button(frame: .zero, pullsDown: false)
        button.target = context.coordinator
        button.action = #selector(Coordinator.picked(_:))
        button.setAccessibilityLabel(String(localized: "Subject"))
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return button
    }

    func updateNSView(_ button: Button, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        if coordinator.shown != options {
            button.removeAllItems()
            // `addItems(withTitles:)` drops duplicate titles; menu items keep them.
            for option in options {
                button.menu?.addItem(NSMenuItem(title: option.title, action: nil, keyEquivalent: ""))
            }
            coordinator.shown = options
        }
        let index = options.firstIndex { $0.id == selection } ?? 0
        if button.indexOfSelectedItem != index, options.indices.contains(index) {
            button.selectItem(at: index)
        }
        button.isEnabled = context.environment.isEnabled
    }

    /// As wide as offered, like a SwiftUI menu picker; its own width when the size is left open.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: Button, context: Context) -> CGSize? {
        let fitting = nsView.intrinsicContentSize
        return CGSize(width: proposal.width ?? fitting.width, height: fitting.height)
    }
}

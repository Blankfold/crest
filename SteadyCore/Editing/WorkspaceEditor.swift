import Foundation

/// Performs edits and records them with an `UndoManager`, so ⌘Z and ⇧⌘Z work. The owner of
/// the data says how an edit is applied.
@MainActor
public final class WorkspaceEditor {
    private let apply: @MainActor (WorkspaceEdit) -> Void
    /// The managers that hold undo steps of this editor.
    private let managers = NSHashTable<UndoManager>.weakObjects()

    public init(apply: @escaping @MainActor (WorkspaceEdit) -> Void) {
        self.apply = apply
    }

    /// Forgets every undo and redo step, for when the data they would change has been
    /// replaced: applying them to other data would mix the two.
    public func forgetHistory() {
        for manager in managers.allObjects { manager.removeAllActions(withTarget: self) }
    }

    /// Applies `edit` (nothing for `nil`) and registers its inverse under `actionName`.
    public func perform(_ edit: WorkspaceEdit?, undoManager: UndoManager?, actionName: String = "") {
        guard let edit else { return }
        apply(edit)
        guard let undoManager else { return }
        managers.add(undoManager)
        undoManager.registerUndo(withTarget: self) { [weak undoManager] editor in
            // `UndoManager` runs its handlers on the thread that called undo: the main thread.
            MainActor.assumeIsolated {
                editor.perform(edit.inverted, undoManager: undoManager, actionName: actionName)
            }
        }
        if !actionName.isEmpty { undoManager.setActionName(actionName) }
    }
}

import Foundation
import Testing
@testable import SteadyCore

@Suite("Undo after the data is replaced (M11)")
@MainActor
struct WorkspaceEditorTests {
    @Test func forgetHistoryRemovesUndoSteps() throws {
        var workspace = TestGrades16Profile().makeWorkspace(trackingStartedAt: Date(timeIntervalSince1970: 0))
        let subject = Subject(name: "Maths")
        workspace.subjects = [subject]
        var applied = 0
        let editor = WorkspaceEditor { _ in applied += 1 }
        let manager = UndoManager()
        manager.groupsByEvent = false
        let exam = Assessment(subjectID: subject.id, kindKey: "test", date: Date(timeIntervalSince1970: 0))

        manager.beginUndoGrouping()
        editor.perform(workspace.editSaving(exam), undoManager: manager, actionName: "Add")
        manager.endUndoGrouping()
        #expect(manager.canUndo)

        editor.forgetHistory()
        #expect(!manager.canUndo && !manager.canRedo)
        #expect(applied == 1)
    }
}

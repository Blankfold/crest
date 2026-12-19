import AppKit
import os
import SteadyCore
import UniformTypeIdentifiers

/// The file dialogs and messages of export, import, restore and erase (PLAN §4.3), shared by
/// Settings › Data and the main window's data problem page.
@MainActor
enum DataActions {
    private static let logger = Logger(subsystem: "app.blankfold.steady", category: "data")

    /// A save panel for `Steady <date>.steady.json`.
    static func chooseExportFile() -> URL? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        let day = Date().formatted(.iso8601.year().month().day())
        panel.nameFieldStringValue = "Steady \(day).steady.json"
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func chooseImportFile() -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// Selects the backups folder in Finder, or the data folder while there is none.
    static func showBackups(of model: AppModel) {
        guard let folder = model.dataFolder else { return }
        let backups = folder.appending(path: Store.backupsFolderName, directoryHint: .isDirectory)
        let exists = FileManager.default.fileExists(atPath: backups.path(percentEncoded: false))
        NSWorkspace.shared.activateFileViewerSelecting([exists ? backups : folder])
    }

    static func date(of backup: BackupFile) -> String {
        backup.date.formatted(date: .abbreviated, time: .shortened)
    }

    /// Why an import failed, in plain words. The data is unchanged in every case.
    static func importFailure(_ error: any Error) -> String {
        log(error)
        guard case Store.StoreError.document(let problem) = error else {
            return String(localized: "Steady couldn't import that file. Nothing was changed.")
        }
        return switch problem {
        case .unreadable:
            String(localized: "This file isn't Steady data, or it is damaged. Nothing was changed.")
        case .schemaTooNew:
            String(localized: "This file is from a newer version of Steady. Nothing was changed.")
        case .unknownProfile:
            String(localized: "This file uses a grading system this version of Steady doesn't know. Nothing was changed.")
        case .migrationFailed:
            String(localized: "Steady couldn't convert this file from an older version. Nothing was changed.")
        }
    }

    /// Error text can name files, so it is private (no user data in logs).
    static func log(_ error: any Error) {
        logger.error("A data action failed: \(error.localizedDescription, privacy: .private)")
    }
}

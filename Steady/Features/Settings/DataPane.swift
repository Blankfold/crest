import SteadyCore
import SwiftUI

/// Settings › Data (PLAN §4.3, §7.3): export, import, backups and erase. Everything that
/// replaces or deletes data asks first.
struct DataPane: View {
    let model: AppModel
    let setUp: () -> Void
    @State private var backups: [BackupFile] = []
    @State private var pending: Pending?
    @State private var failure: String?

    /// What waits for the user's confirmation.
    private enum Pending {
        case importFile(URL)
        case restore(BackupFile)
        case erase
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("Export") {
                    Button("Export…") { export() }
                        .disabled(model.workspace == nil)
                }
                LabeledContent("Import") {
                    Button("Import…") { chooseImport() }
                        .disabled(!model.canReplaceData)
                }
            } footer: {
                footnote("An export holds all your subjects, exams, grades and study time. Importing replaces what is in Steady.")
            }
            Section {
                LabeledContent("Restore") {
                    Menu("Choose a Backup") {
                        ForEach(backups, id: \.url) { backup in
                            Button(DataActions.date(of: backup)) { pending = .restore(backup) }
                        }
                    }
                    .fixedSize()
                    .disabled(backups.isEmpty || !model.canReplaceData)
                }
                LabeledContent("Backup files") {
                    Button("Show in Finder") { DataActions.showBackups(of: model) }
                        .disabled(model.dataFolder == nil)
                }
            } header: {
                Text("Backups")
            } footer: {
                footnote("Steady keeps backups on this Mac by itself, and makes one before every import or restore.")
            }
            Section {
                LabeledContent("All data and backups") {
                    Button("Erase All Data…", role: .destructive) { pending = .erase }
                        .disabled(!model.canReplaceData)
                }
                if model.timer != nil {
                    footnote("Stop the timer to import, restore or erase.")
                }
                if let failure {
                    Label {
                        Text(verbatim: failure)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle")
                    }
                    .font(SteadyFont.label)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .task(id: model.dataGeneration) { backups = await model.backups() }
        .alert(title, isPresented: isAsking, presenting: pending) { action in
            switch action {
            case .importFile(let url):
                Button("Import", role: .destructive) { importData(url) }
            case .restore(let backup):
                Button("Restore", role: .destructive) { restore(backup) }
            case .erase:
                Button("Erase All Data", role: .destructive) { erase() }
            }
            Button("Cancel", role: .cancel) {}
        } message: { action in
            switch action {
            case .importFile:
                Text("Everything in Steady is replaced by the file. A backup of your current data is made first.")
            case .restore(let backup):
                Text("Everything in Steady is replaced by the backup from \(DataActions.date(of: backup)). A backup of your current data is made first.")
            case .erase:
                Text("Your subjects, exams, grades, study time and all backups are deleted from this Mac. This can't be undone. Files you exported stay.")
            }
        }
    }

    private var title: LocalizedStringKey {
        switch pending {
        case .importFile: "Replace your data?"
        case .restore: "Restore this backup?"
        case .erase, nil: "Erase all data?"
        }
    }

    private var isAsking: Binding<Bool> {
        Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })
    }

    private func footnote(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(SteadyFont.caption)
            .foregroundStyle(SteadyColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func export() {
        failure = nil
        guard let url = DataActions.chooseExportFile() else { return }
        run({ try await model.export(to: url) }) { error in
            DataActions.log(error)
            return String(localized: "Steady couldn't export your data.")
        }
    }

    /// The file is checked before the user is asked to replace anything with it.
    private func chooseImport() {
        failure = nil
        guard let url = DataActions.chooseImportFile() else { return }
        run({
            try await model.checkImport(of: url)
            pending = .importFile(url)
        }, failure: DataActions.importFailure)
    }

    private func importData(_ url: URL) {
        run({ try await model.importData(from: url) }, failure: DataActions.importFailure)
    }

    private func restore(_ backup: BackupFile) {
        run({ try await model.restore(backup) }) { error in
            DataActions.log(error)
            return String(localized: "Steady couldn't restore that backup.")
        }
    }

    private func erase() {
        run({
            try await model.eraseAllData()
            setUp()
        }) { error in
            DataActions.log(error)
            return String(localized: "Steady couldn't erase everything. Some files may still be there.")
        }
    }

    private func run(
        _ action: @escaping @MainActor () async throws -> Void,
        failure message: @escaping @MainActor (any Error) -> String
    ) {
        failure = nil
        Task {
            do {
                try await action()
            } catch {
                failure = message(error)
            }
            backups = await model.backups()
        }
    }
}

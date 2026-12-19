import SteadyCore
import SwiftUI

/// The page shown when the data file can't be used (K-2): what happened, and the way out.
/// §4.3: the user is offered the latest backup, never silently started empty.
struct DataProblemView: View {
    let model: AppModel
    @State private var confirms = false
    @State private var restoreFailed = false

    var body: some View {
        EmptyStateView(title: title, message: message, systemImage: "exclamationmark.triangle") {
            VStack(spacing: Spacing.s) {
                if let backup = model.latestBackup {
                    Button("Restore Backup…") { confirms = true }
                        .buttonStyle(.steadyPrimary)
                        .disabled(!model.canReplaceData)
                    Text("Latest backup: \(DataActions.date(of: backup))")
                        .font(SteadyFont.caption)
                        .foregroundStyle(SteadyColor.textSecondary)
                } else if model.dataState == .setAside {
                    Text("There is no backup. Quit and reopen Steady to set it up again.")
                        .font(SteadyFont.label)
                        .foregroundStyle(SteadyColor.textSecondary)
                }
                Button("Show in Finder") { DataActions.showBackups(of: model) }
                    .buttonStyle(.steadySecondary)
                    .disabled(model.dataFolder == nil)
                if restoreFailed {
                    Text("Steady couldn't restore that backup.")
                        .font(SteadyFont.label)
                        .foregroundStyle(SteadyColor.textPrimary)
                }
            }
        }
        .alert("Restore this backup?", isPresented: $confirms) {
            Button("Restore", role: .destructive, action: restore)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Steady continues with the backup. The file it couldn't use is set aside or backed up first.")
        }
    }

    private var title: LocalizedStringKey {
        switch model.dataState {
        case .setAside: "Your data couldn't be read"
        case .unsupported: "This version of Steady can't use your data"
        default: "Steady couldn't open its data folder."
        }
    }

    private var message: LocalizedStringKey {
        switch model.dataState {
        case .setAside:
            "Steady couldn't read its data file. It was set aside; nothing was overwritten."
        case .unsupported:
            "It may be from a newer version of Steady. It was left untouched, and changes aren't saved."
        default:
            "Quit Steady and open it again. Your files were not changed."
        }
    }

    private func restore() {
        guard let backup = model.latestBackup else { return }
        restoreFailed = false
        Task {
            do {
                try await model.restore(backup)
            } catch {
                DataActions.log(error)
                restoreFailed = true
            }
        }
    }
}

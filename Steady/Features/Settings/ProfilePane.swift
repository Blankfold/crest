import SteadyCore
import SwiftUI

/// Edits the setup later (§7.1: everything is changeable in Settings). Changes go to a draft
/// and apply on Save, so half-made edits never reach the data.
struct ProfilePane: View {
    let model: AppModel
    let setUp: () -> Void
    @State private var draft: Workspace?
    /// The workspace the draft was made from.
    @State private var baseline: Workspace?

    var body: some View {
        content
            .frame(width: 660, height: 560)
            // Keep following the data unless there are edits to lose (switching tabs too).
            .onAppear { reloadIfUnedited() }
            .onChange(of: model.workspace) { reloadIfUnedited() }
            // Imported, restored or erased: a draft of the old data must not be saved over it.
            .onChange(of: model.dataGeneration) { reload() }
    }

    @ViewBuilder private var content: some View {
        if let binding = Binding($draft), let draft,
            let profile = ProfileRegistry.shipped.profile(for: draft.profile),
            let ui = ProfileUIRegistry.ui(for: draft.profile) {
            let issues = profile.setupIssues(draft)
            VStack(spacing: 0) {
                ScrollView {
                    ui.setupView(workspace: binding)
                        .padding(Spacing.xl)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                SetupIssuesView(issues: issues, subjects: draft.subjects)
                Hairline()
                buttons(profile: profile, draft: draft, issues: issues)
            }
            .background(SteadyColor.canvas)
        } else if model.dataState == .notSetUp {
            VStack(spacing: Spacing.m) {
                Text("Steady isn't set up yet.")
                Button("Set Up Steady…", action: setUp)
                    .buttonStyle(.steadyPrimary)
            }
        } else {
            Text("Your setup can't be changed right now.")
                .foregroundStyle(SteadyColor.textSecondary)
        }
    }

    private func buttons(profile: any GradingProfile, draft: Workspace, issues: [SetupIssue]) -> some View {
        let isEdited = draft != baseline
        return HStack {
            if isEdited {
                Text("Unsaved changes")
                    .font(SteadyFont.label)
                    .foregroundStyle(SteadyColor.textSecondary)
            }
            Spacer()
            Button("Revert") { reload() }
                .buttonStyle(.steadySecondary)
                .disabled(!isEdited)
            Button("Save") {
                model.update { profile.applySetup(draft, to: &$0) }
                reload()
            }
            .buttonStyle(.steadyPrimary)
            .disabled(!isEdited || model.dataState != .ready || issues.contains(where: \.blocksSetup))
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.m)
    }

    private func reloadIfUnedited() {
        if draft == baseline { reload() }
    }

    private func reload() {
        draft = model.workspace
        baseline = model.workspace
    }
}

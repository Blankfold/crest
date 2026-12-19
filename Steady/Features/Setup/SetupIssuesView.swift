import SteadyCore
import SwiftUI

/// The setup's errors and warnings, below the setup form. Issues that block finishing have
/// their own symbol.
struct SetupIssuesView: View {
    let issues: [SetupIssue]
    let subjects: [Subject]

    var body: some View {
        if !issues.isEmpty {
            VStack(spacing: 0) {
                Hairline()
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        // Blocking issues first: they are what stops the user.
                        ForEach(Array(sorted.enumerated()), id: \.offset) { _, issue in
                            row(issue)
                        }
                    }
                    .padding(.horizontal, Spacing.xl)
                    .padding(.vertical, Spacing.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 130)
                .fixedSize(horizontal: false, vertical: issues.count < 4)
            }
            .background(SteadyColor.surface)
        }
    }

    private var sorted: [SetupIssue] {
        issues.filter(\.blocksSetup) + issues.filter { !$0.blocksSetup }
    }

    private func row(_ issue: SetupIssue) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Image(systemName: symbol(issue))
                .accessibilityLabel(Text(issue.severity == .error ? "Error" : "Warning"))
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(issue.message)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: detail(issue))
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textSecondary)
            }
        }
        .font(SteadyFont.label)
        .accessibilityElement(children: .combine)
    }

    private func symbol(_ issue: SetupIssue) -> String {
        if issue.blocksSetup { return "xmark.octagon" }
        return issue.severity == .error ? "exclamationmark.triangle" : "info.circle"
    }

    /// The subjects concerned and the rule IDs.
    private func detail(_ issue: SetupIssue) -> String {
        let names = issue.subjectIDs.compactMap { id in subjects.first { $0.id == id }?.name }
        return [names.formatted(.list(type: .and)), issue.ruleRefs.joined(separator: ", ")]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}

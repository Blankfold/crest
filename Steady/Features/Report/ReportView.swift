import SteadyCore
import SwiftUI

/// §7.3: the grading profile's report. Generic: it renders any profile's
/// `QualificationReport` (§5.4) through `ReportPresentation`:
/// - the headline (e.g. the average grade) with the key figures and the checks at a glance,
///   and the D-11 note;
/// - the provenance banner and the marker legend (D-43);
/// - setup problems that keep the report from being calculated;
/// - each section as a grid with counted / not counted / ×2 markers, then its totals; every
///   cell opens its details and, where allowed, an inline assumption (D-04);
/// - the pass checks with plain-language explanations and rule IDs;
/// - "How this is calculated".
///
/// The report is projected (`.projectMissing`): everything not known yet is visibly marked.
struct ReportView: View {
    let context: ExamContext
    @State private var openCell: String?
    @State private var cache = ReportCache()

    var body: some View {
        if let presentation = cache.presentation(for: context.workspace, profile: context.profile) {
            content(presentation)
        } else {
            EmptyStateView(
                title: "Nothing to calculate yet",
                message: "Once your courses and grades are in, your result is calculated here.",
                systemImage: "doc.text")
        }
    }

    private func content(_ presentation: ReportPresentation) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                ReportHeader(presentation: presentation)
                ProvenanceBanner(provenance: presentation.provenance)
                SetupProblems(
                    issues: context.profile.setupIssues(context.workspace), subjects: context.workspace.subjects)
                ForEach(presentation.sections) { section in
                    ReportGridView(section: section, presentation: presentation, context: context, openCell: $openCell)
                }
                ReportChecksView(presentation: presentation)
                MethodDisclosure(method: presentation.method)
            }
            .padding(Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Keeps the last presentation, so opening a popover or a timer tick doesn't run the
/// calculation again; a changed workspace or language does.
@MainActor
private final class ReportCache {
    private var workspace: Workspace?
    private var locale: Locale?
    private var cached: ReportPresentation?

    func presentation(for workspace: Workspace, profile: any GradingProfile) -> ReportPresentation? {
        let locale = Locale.current
        if workspace == self.workspace, locale == self.locale { return cached }
        let report = profile.qualification(workspace, projection: .projectMissing, calendar: SystemClock().calendar)
        cached = report.map { ReportPresentation($0, scale: profile.scale, locale: locale) }
        self.workspace = workspace
        self.locale = locale
        return cached
    }
}

/// The headline figure (e.g. "2,5"), the key figures and the checks at a glance; the D-11
/// note underneath.
private struct ReportHeader: View {
    let presentation: ReportPresentation

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            FlowLayout(spacing: Spacing.xxl, lineSpacing: Spacing.m) {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(presentation.headline.label.resolved)
                        .font(SteadyFont.caption)
                        .foregroundStyle(SteadyColor.textSecondary)
                    ReportValueView(value: presentation.headline.value, font: SteadyFont.figure)
                    if presentation.headline.value.text == nil {
                        Text("Still open")
                            .font(SteadyFont.caption)
                            .foregroundStyle(SteadyColor.textSecondary)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(ReportFigureRow.spoken(presentation.headline)))
                ForEach(Array(presentation.keyFigures.enumerated()), id: \.offset) { _, figure in
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(figure.label.resolved)
                            .font(SteadyFont.caption)
                            .foregroundStyle(SteadyColor.textSecondary)
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                            ReportValueView(value: figure.value)
                            if let outOf = figure.outOf {
                                Text("of \(outOf)")
                                    .font(SteadyFont.caption)
                                    .foregroundStyle(SteadyColor.textSecondary)
                            }
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(ReportFigureRow.spoken(figure)))
                }
            }
            CheckCountsView(counts: presentation.checkCounts)
            // D-11.
            Text("Unofficial calculation. Your school's result is binding.")
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
        }
    }
}

/// "9 met · 0 not met · 0 open", each with its symbol; only the counts that aren't 0.
private struct CheckCountsView: View {
    let counts: ReportPresentation.CheckCounts

    var body: some View {
        FlowLayout(spacing: Spacing.l, lineSpacing: Spacing.xs) {
            if counts.failed > 0 {
                Label { Text("\(counts.failed) checks not met") } icon: { CheckSymbol(status: .failed) }
            }
            if counts.open > 0 {
                Label { Text("\(counts.open) checks still open") } icon: { CheckSymbol(status: .open) }
            }
            if counts.passed > 0 {
                Label { Text("\(counts.passed) checks met") } icon: { CheckSymbol(status: .passed) }
            }
        }
        .font(SteadyFont.label)
        .foregroundStyle(SteadyColor.textPrimary)
        .accessibilityElement(children: .combine)
    }
}

/// A check's status as a shape, not a colour (D-43: no extra hues).
struct CheckSymbol: View {
    let status: PassCheck.Status

    var body: some View {
        Image(systemName: symbol)
            .foregroundStyle(status == .open ? SteadyColor.textSecondary : SteadyColor.textPrimary)
            .accessibilityHidden(true)
    }

    private var symbol: String {
        switch status {
        case .passed: "checkmark.circle"
        case .failed: "xmark.circle.fill"
        case .open: "circle.dashed"
        }
    }
}

/// §7.3 provenance banner: how much of the report rests on estimates, projections or nothing
/// yet; the marker legend (D-43) below it.
private struct ProvenanceBanner: View {
    let provenance: Provenance

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            if provenance.kind == .official {
                Text("Every value is an official grade or result.")
            } else {
                if provenance.estimateCount > 0 {
                    Text("Includes \(provenance.estimateCount) estimates from graded work.")
                }
                if provenance.projectedCount > 0 {
                    Text("Includes \(provenance.projectedCount) projected values.")
                }
                if provenance.missingCount > 0 {
                    Text("\(provenance.missingCount) values have no basis yet, so parts of the result are still open.")
                }
            }
            Legend()
        }
        .font(SteadyFont.label)
        .foregroundStyle(SteadyColor.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SteadyColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}

/// The D-43 markers with examples, so the grid can be read without guessing. Wraps, so it
/// never makes the page wider than the window.
private struct Legend: View {
    var body: some View {
        let locale = Locale.current
        let estimate = GradeEstimate(Rational(47, 5)!).formatted(locale: locale)
        let number = { (value: Int) in value.formatted(.number.locale(locale).grouping(.never)) }
        FlowLayout(spacing: Spacing.l, lineSpacing: Spacing.xs) {
            item(MarkedValue(text: number(11), font: SteadyFont.caption), "official")
            item(MarkedValue(text: estimate, state: .estimate, font: SteadyFont.caption), "estimate")
            item(MarkedValue(text: number(9), state: .projected, font: SteadyFont.caption), "projected")
            item(MarkedValue(text: number(12), counting: .counted, font: SteadyFont.caption), "counted")
            item(MarkedValue(text: number(13), counting: .countedTwice, font: SteadyFont.caption), "counted twice")
            item(MarkedValue(text: number(7), counting: .notCounted, font: SteadyFont.caption), "not counted")
            item(Text(verbatim: "–").font(SteadyFont.caption).foregroundStyle(SteadyColor.textTertiary), "no basis yet")
        }
        .accessibilityHidden(true)   // every cell says its state itself
    }

    private func item(_ sample: some View, _ name: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            sample
            Text(name)
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
        }
        .fixedSize()
    }
}

/// Errors and warnings of the setup that matter for the calculation, with a way to Settings.
private struct SetupProblems: View {
    let issues: [SetupIssue]
    let subjects: [Subject]

    var body: some View {
        if !issues.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                ForEach(Array(issues.enumerated()), id: \.offset) { _, issue in
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                        Image(systemName: issue.severity == .error ? "exclamationmark.triangle" : "info.circle")
                            .foregroundStyle(SteadyColor.textSecondary)
                            .accessibilityLabel(Text(issue.severity == .error ? "Error" : "Warning"))
                        VStack(alignment: .leading, spacing: Spacing.xxs) {
                            Text(issue.message)
                                .foregroundStyle(SteadyColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(verbatim: detail(issue))
                                .font(SteadyFont.caption)
                                .foregroundStyle(SteadyColor.textSecondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                SettingsLink {
                    Text("Change the Setup in Settings…")
                }
            }
            .font(SteadyFont.label)
        }
    }

    /// The subjects concerned and the rule IDs.
    private func detail(_ issue: SetupIssue) -> String {
        let names = issue.subjectIDs.compactMap { id in subjects.first { $0.id == id }?.name }
        return [names.formatted(.list(type: .and)), issue.ruleRefs.joined(separator: ", ")]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}

/// §7.3: every pass check with its status, a plain-language explanation and the rule IDs.
private struct ReportChecksView: View {
    let presentation: ReportPresentation

    var body: some View {
        if !presentation.checks.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text("Checks")
                    .font(SteadyFont.sectionTitle)
                    .foregroundStyle(SteadyColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: Spacing.m) {
                    ForEach(presentation.checks) { check in
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                            CheckSymbol(status: check.status)
                            VStack(alignment: .leading, spacing: Spacing.xxs) {
                                Text(check.explanation)
                                    .font(SteadyFont.label)
                                    .foregroundStyle(SteadyColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(verbatim: check.ruleRefs.joined(separator: ", "))
                                    .font(SteadyFont.caption)
                                    .foregroundStyle(SteadyColor.textSecondary)
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(spoken(check)))
                    }
                }
                .padding(Spacing.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(SteadyColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            }
        }
    }

    private func spoken(_ check: ReportPresentation.Check) -> String {
        let status = switch check.status {
        case .passed: String(localized: "Met")
        case .failed: String(localized: "Not met")
        case .open: String(localized: "Still open")
        }
        return String(localized: "\(status): \(String(localized: check.explanation)) Rules \(check.ruleRefs.joined(separator: ", "))")
    }
}

/// §7.3 "How this is calculated", closed by default.
private struct MethodDisclosure: View {
    let method: [ReportNote]
    @State private var isExpanded = false

    var body: some View {
        if !method.isEmpty {
            DisclosureRow(isExpanded: $isExpanded) {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    ForEach(Array(method.enumerated()), id: \.offset) { _, note in
                        ReportNoteView(note: note)
                    }
                }
                .padding(.top, Spacing.s)
                .frame(maxWidth: 640, alignment: .leading)
            } label: {
                Text("How this is calculated")
                    .font(SteadyFont.sectionTitle)
                    .foregroundStyle(SteadyColor.textPrimary)
            }
        }
    }
}

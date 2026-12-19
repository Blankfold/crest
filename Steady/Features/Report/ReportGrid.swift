import SteadyCore
import SwiftUI

extension ReportText {
    /// The text in the app's language; user data as is.
    var resolved: String {
        switch self {
        case .localized(let resource): String(localized: resource)
        case .verbatim(let text): text
        }
    }
}

extension ReportPresentation.Mark {
    var countingMark: CountingMark {
        switch self {
        case .none: .none
        case .counted: .counted
        case .countedTwice: .countedTwice
        case .notCounted: .notCounted
        }
    }
}

/// A value of the report with its D-43 marks, or "–" while there is no basis yet.
struct ReportValueView: View {
    let value: ReportPresentation.Value
    var font: Font = SteadyFont.value

    var body: some View {
        if let text = value.text, let state = value.state {
            MarkedValue(text: text, state: state, counting: value.mark.countingMark, font: font)
        } else {
            Text(verbatim: "–")
                .font(font)
                .foregroundStyle(SteadyColor.textTertiary)
                .accessibilityLabel(Text("no basis yet"))
        }
    }

    /// What VoiceOver reads for the value.
    static func spoken(_ value: ReportPresentation.Value) -> String {
        guard let text = value.text, let state = value.state else { return String(localized: "no basis yet") }
        return MarkedValue.spokenText(text, state: state, counting: value.mark.countingMark)
    }
}

/// One section of the report as a grid (§7.3): rows × columns with D-43 marks, then the
/// section's totals. Every cell is a button that opens its details and, where allowed, the
/// user's assumption (D-04).
struct ReportGridView: View {
    let section: ReportPresentation.Section
    let presentation: ReportPresentation
    let context: ExamContext
    @Binding var openCell: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(section.title.resolved)
                .font(SteadyFont.sectionTitle)
                .foregroundStyle(SteadyColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if section.hasGrid {
                // Too wide for the window: scroll sideways rather than widen the page (a page
                // wider than its column spills over the sidebar).
                ViewThatFits(in: .horizontal) {
                    grid
                    ScrollView(.horizontal) {
                        grid
                    }
                }
            }
            if !section.totals.isEmpty {
                totals
            }
        }
    }

    private var grid: some View {
        Grid(alignment: .leading, horizontalSpacing: Spacing.l, verticalSpacing: Spacing.xs) {
            GridRow {
                Text(verbatim: "")
                ForEach(Array(section.columns.enumerated()), id: \.offset) { _, column in
                    Text(column.resolved)
                        .multilineTextAlignment(.trailing)
                        .gridColumnAlignment(.trailing)
                }
            }
            .font(SteadyFont.caption)
            .foregroundStyle(SteadyColor.textSecondary)
            .accessibilityHidden(true)
            Hairline().gridCellUnsizedAxes(.horizontal)
            ForEach(section.rows) { row in
                GridRow {
                    rowLabel(row)
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { _, cell in
                        if let cell {
                            ReportCellButton(cell: cell, presentation: presentation, context: context, openCell: $openCell)
                        } else {
                            Text(verbatim: "")
                                .accessibilityHidden(true)
                        }
                    }
                }
                Hairline().gridCellUnsizedAxes(.horizontal)
            }
        }
        .padding(Spacing.m)
        .background(SteadyColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }

    private func rowLabel(_ row: ReportPresentation.Row) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Text(row.label.resolved)
                .font(SteadyFont.body)
                .foregroundStyle(SteadyColor.textPrimary)
            if let note = row.note {
                Text(note.resolved)
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textSecondary)
            }
        }
        .frame(minWidth: 160, alignment: .leading)
        .padding(.vertical, Spacing.xxs)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var totals: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(Array(section.totals.enumerated()), id: \.offset) { _, figure in
                ReportFigureRow(figure: figure)
            }
        }
    }
}

/// A labelled figure as one line, e.g. "Total   570 of 900".
struct ReportFigureRow: View {
    let figure: ReportPresentation.Figure

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Text(figure.label.resolved)
                .font(SteadyFont.label)
                .foregroundStyle(SteadyColor.textSecondary)
            Spacer(minLength: Spacing.l)
            ReportValueView(value: figure.value)
            if let outOf = figure.outOf {
                Text("of \(outOf)")
                    .font(SteadyFont.label)
                    .foregroundStyle(SteadyColor.textSecondary)
            }
        }
        .frame(maxWidth: 420)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(ReportFigureRow.spoken(figure)))
    }

    static func spoken(_ figure: ReportPresentation.Figure) -> String {
        let value = ReportValueView.spoken(figure.value)
        guard let outOf = figure.outOf else { return "\(figure.label.resolved): \(value)" }
        return String(localized: "\(figure.label.resolved): \(value) of \(outOf)")
    }
}

/// A grid cell: the value with its marks; click, Space or Return opens its details.
private struct ReportCellButton: View {
    let cell: ReportPresentation.Cell
    let presentation: ReportPresentation
    let context: ExamContext
    @Binding var openCell: String?

    var body: some View {
        Button {
            openCell = cell.id
        } label: {
            ReportValueView(value: cell.value)
                .frame(minWidth: 56, alignment: .trailing)
                .padding(.vertical, Spacing.xxs)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(Text(cell.details.first?.text.resolved ?? ""))
        .accessibilityLabel(Text(verbatim: "\(cell.row.resolved), \(cell.column.resolved): \(ReportValueView.spoken(cell.value))"))
        .accessibilityHint(cell.assumption == nil
            ? Text("Shows where the value comes from.")
            : Text("Shows where the value comes from and lets you assume one."))
        .popover(isPresented: Binding(
            get: { openCell == cell.id },
            set: { if !$0, openCell == cell.id { openCell = nil } }
        ), arrowEdge: .bottom) {
            ReportCellDetail(cellID: cell.id, presentation: presentation, context: context)
        }
    }
}

/// The popover of a cell: the value, its state, why it counts or not (D-05) with rule IDs,
/// and the user's assumption where one is allowed (D-04).
private struct ReportCellDetail: View {
    let cellID: String
    let presentation: ReportPresentation
    let context: ExamContext

    var body: some View {
        // The cell is looked up again so the popover shows the new value after an edit.
        if let cell = presentation.cell(cellID) {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text(verbatim: "\(cell.row.resolved) · \(cell.column.resolved)")
                    .font(SteadyFont.sectionTitle)
                    .foregroundStyle(SteadyColor.textPrimary)
                HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                    ReportValueView(value: cell.value, font: SteadyFont.figure)
                    Text(stateName(cell.value))
                        .font(SteadyFont.label)
                        .foregroundStyle(SteadyColor.textSecondary)
                }
                .accessibilityElement(children: .combine)
                ForEach(Array(cell.details.enumerated()), id: \.offset) { _, note in
                    ReportNoteView(note: note)
                }
                if let assumption = cell.assumption {
                    Hairline()
                    assumptionPicker(assumption)
                }
            }
            .padding(Spacing.l)
            .frame(width: 320, alignment: .leading)
        }
    }

    private func stateName(_ value: ReportPresentation.Value) -> LocalizedStringKey {
        switch value.state {
        case .official: "official"
        case .estimate: "estimate"
        case .projected: "projected"
        case nil: "no basis yet"
        }
    }

    private func assumptionPicker(_ assumption: ReportAssumption) -> some View {
        let scale = context.profile.scale
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            Picker("Your assumption", selection: Binding(
                get: { assumption.value },
                set: { value in
                    context.model.perform(
                        context.workspace.editSettingAssumption(value, for: assumption.key, profile: context.profile),
                        undoManager: context.undoManager, actionName: "Assumption")
                }
            )) {
                Text("Automatic").tag(GradeValue?.none)
                Divider()
                ForEach(Array(scale.values.reversed()), id: \.self) { value in
                    Text(verbatim: scale.format(value, locale: .current)).tag(GradeValue?.some(value))
                }
            }
            .pickerStyle(.menu)
            .fixedSize()
            .disabled(!context.canEdit)
            Text("Used only until a grade or graded work exists. Automatic uses the subject's average.")
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A sentence of the report with its rule IDs underneath.
struct ReportNoteView: View {
    let note: ReportNote

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(note.text.resolved)
                .font(SteadyFont.label)
                .foregroundStyle(SteadyColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if !note.ruleRefs.isEmpty {
                Text(verbatim: note.ruleRefs.joined(separator: ", "))
                    .font(SteadyFont.caption)
                    .foregroundStyle(SteadyColor.textSecondary)
                    .accessibilityLabel(Text("Rules \(note.ruleRefs.joined(separator: ", "))"))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

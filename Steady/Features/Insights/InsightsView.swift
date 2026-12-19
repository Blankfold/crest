import Charts
import SteadyCore
import SwiftUI

/// §8 Insights: study time against results, said honestly. A scatter of every eligible exam,
/// a subject filter, and below eight exams nothing but "not enough data yet". From eight on, one
/// plain sentence from the rank correlation and a split at the median study time. No numbers
/// that look more precise than they are, no line, no advice.
struct InsightsView: View {
    let context: ExamContext
    @State private var filter: SubjectID?
    @State private var showsTable = false

    private let clock = SystemClock()

    var body: some View {
        let all = InsightsEligibility.points(
            context.workspace, scale: context.profile.scale, calendar: clock.calendar)
        if all.isEmpty {
            EmptyStateView(
                title: "Not enough data yet",
                message: "After a few graded exams, this shows how your study time and your results went together.",
                systemImage: "chart.dots.scatter")
        } else {
            page(all)
        }
    }

    private func page(_ all: [InsightsPoint]) -> some View {
        let subjects = context.workspace.subjects
            .filter { subject in all.contains { $0.subjectID == subject.id } }
            .sorted(by: ExamContext.byName)
        // A filter on a subject that has lost its eligible exams falls back to all subjects.
        let selected = subjects.first { $0.id == filter }
        let shown = selected.map { subject in all.filter { $0.subjectID == subject.id } } ?? all
        let scale = selected == nil ? nil : context.profile.scale
        let summary = InsightsSummary(points: shown)
        return ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                if subjects.count > 1 {
                    Picker("Subject", selection: Binding(get: { selected?.id }, set: { filter = $0 })) {
                        Text("All subjects").tag(SubjectID?.none)
                        Divider()
                        ForEach(subjects) { subject in
                            Text(verbatim: subject.name).tag(Optional(subject.id))
                        }
                    }
                    .fixedSize()
                }
                SummaryView(summary: summary, scale: scale)
                InsightsChart(points: shown, scale: scale, context: context)
                if selected == nil {
                    note("Subjects aren't directly comparable: results are shown as a position on each scale, the worst at the bottom and the best at the top.")
                }
                table(shown)
                Hairline()
                note("This shows what happened together, not what caused it. One more exam can change it.")
                note("Only graded exams count, and only if Steady could see all the study time before them. Exams in your first 14 days and exams you excluded are left out.")
            }
            .padding(Spacing.xl)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(SteadyFont.caption)
            .foregroundStyle(SteadyColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The chart as a table: the audio-graph alternative for VoiceOver (§7.4), and for anyone
    /// who wants the values.
    private func table(_ points: [InsightsPoint]) -> some View {
        DisclosureRow(isExpanded: $showsTable) {
            Grid(alignment: .leading, horizontalSpacing: Spacing.l, verticalSpacing: Spacing.xs) {
                GridRow {
                    Text("Exam")
                    Text("Study time").gridColumnAlignment(.trailing)
                    Text("Result").gridColumnAlignment(.trailing)
                }
                .font(SteadyFont.caption)
                .foregroundStyle(SteadyColor.textSecondary)
                ForEach(points.sorted { $0.date < $1.date }) { point in
                    GridRow {
                        Text(verbatim: "\(context.subjectName(point.subjectID)), \(point.date.formatted(.dateTime.day().month().year()))")
                        Text(verbatim: InsightsText.studyTime(point.studyTime))
                            .accessibilityLabel(Text(verbatim: InsightsText.spokenStudyTime(point.studyTime)))
                        Text(verbatim: context.profile.scale.format(point.grade, locale: .current))
                    }
                    .font(SteadyFont.label)
                    .foregroundStyle(SteadyColor.textPrimary)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, Spacing.s)
        } label: {
            Text("Show as table")
        }
        .font(SteadyFont.label)
        .foregroundStyle(SteadyColor.textSecondary)
    }
}

/// The wording (PLAN §8). Plain sentences; the number of exams always follows.
private struct SummaryView: View {
    let summary: InsightsSummary
    /// The profile's scale when one subject is shown; `nil` for all subjects (shares of a scale).
    let scale: GradeScale?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            switch summary {
            case .notEnoughData(let count, let needed):
                Text("Not enough data yet (\(count) of \(needed) exams).")
                    .font(SteadyFont.sectionTitle)
                    .foregroundStyle(SteadyColor.textPrimary)
            case .finding(let finding):
                Text(verbatim: InsightsText.sentence(for: finding))
                    .font(SteadyFont.sectionTitle)
                    .foregroundStyle(SteadyColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let split = finding.split {
                    let median = InsightsText.studyTime(split.medianStudyTime)
                    Text("More than the median study time (\(median)): average result \(mean(split.above.meanResult)) (n = \(split.above.count))")
                    Text("The median study time or less: average result \(mean(split.atOrBelow.meanResult)) (n = \(split.atOrBelow.count))")
                }
            }
        }
        .font(SteadyFont.body)
        .foregroundStyle(SteadyColor.textSecondary)
        .accessibilityElement(children: .combine)
    }

    /// On the scale (one decimal) for one subject with a numeric scale, else a share of it.
    private func mean(_ position: Double) -> String {
        if let scale, let value = scale.numericValue(atNormalized: position) {
            return value.formatted(.number.precision(.fractionLength(1)))
        }
        return position.formatted(.percent.precision(.fractionLength(0)))
    }
}

/// The scatter. The accent is only the fill of the points (D-41); everything else is neutral.
private struct InsightsChart: View {
    let points: [InsightsPoint]
    let scale: GradeScale?
    let context: ExamContext

    var body: some View {
        Chart(points) { point in
            PointMark(
                x: .value("Study time (hours)", point.studyHours),
                y: .value("Result", point.result))
            .symbolSize(80)
            .foregroundStyle(SteadyColor.accent)
            .accessibilityLabel(
                Text(verbatim: "\(context.subjectName(point.subjectID)), \(point.date.formatted(.dateTime.day().month().year()))"))
            .accessibilityValue(
                Text("\(InsightsText.spokenStudyTime(point.studyTime)), result \(context.profile.scale.format(point.grade, locale: .current))"))
        }
        .chartXScale(domain: 0...xMaximum)
        .chartYScale(domain: -0.05...1.05)
        .chartXAxisLabel(alignment: .center) { Text("Study time (hours)") }
        .chartYAxisLabel(position: .leading) { Text("Result") }
        .chartXAxis {
            AxisMarks { _ in
                AxisGridLine().foregroundStyle(SteadyColor.separator)
                AxisTick().foregroundStyle(SteadyColor.separator)
                AxisValueLabel().foregroundStyle(SteadyColor.textSecondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: ticks.map(\.position)) { value in
                AxisGridLine().foregroundStyle(SteadyColor.separator)
                AxisValueLabel {
                    if let position = value.as(Double.self),
                        let tick = ticks.first(where: { abs($0.position - position) < 1e-9 }) {
                        Text(verbatim: tick.label)
                    }
                }
                .foregroundStyle(SteadyColor.textSecondary)
            }
        }
        .font(SteadyFont.caption)
        .frame(height: 300)
        .accessibilityLabel(Text("Study time against result, one point for each exam"))
    }

    private var xMaximum: Double {
        max((points.map(\.studyHours).max() ?? 0) * 1.1, 1)
    }

    /// Where the result axis is labelled: the profile's own grades for one subject (at most six,
    /// worst at the bottom, so better is always up), 0 to 100 % for all subjects.
    private var ticks: [(position: Double, label: String)] {
        guard let scale else {
            return [0, 0.25, 0.5, 0.75, 1].map { ($0, $0.formatted(.percent.precision(.fractionLength(0)))) }
        }
        let values = scale.values
        let count = min(values.count, 6)
        let chosen = count == values.count
            ? values
            : (0..<count).map { values[Int((Double($0) * Double(values.count - 1) / Double(count - 1)).rounded())] }
        return chosen.compactMap { value in
            scale.normalized(value).map { ($0, scale.format(value, locale: .current)) }
        }
    }
}

/// Words for Insights in the app's language.
enum InsightsText {
    /// §8: one sentence, never a number that looks more precise than it is, then "(n = 12)".
    static func sentence(for finding: InsightsFinding) -> String {
        let n = finding.count
        switch (finding.strength, finding.direction) {
        case (.none, _), (_, nil):
            return String(localized: "No clear link between study time and results so far. (n = \(n))")
        case (.weak, .positive?):
            return String(localized: "A weak tendency: more study time went along with better results. (n = \(n))")
        case (.weak, .negative?):
            return String(localized: "A weak tendency: more study time went along with worse results. (n = \(n))")
        case (.clear, .positive?):
            return String(localized: "A clear tendency: more study time went along with better results. (n = \(n))")
        case (.clear, .negative?):
            return String(localized: "A clear tendency: more study time went along with worse results. (n = \(n))")
        }
    }

    /// "2 hr, 30 min", or a word for none.
    static func studyTime(_ interval: TimeInterval) -> String {
        interval < 60 ? String(localized: "No study time yet") : StudyText.duration(interval)
    }

    static func spokenStudyTime(_ interval: TimeInterval) -> String {
        interval < 60 ? String(localized: "No study time yet") : StudyText.spokenDuration(interval)
    }
}

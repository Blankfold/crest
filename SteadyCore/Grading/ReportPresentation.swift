import Foundation

/// A `QualificationReport` as the report screen shows it (PLAN §7.3, D-43): every number
/// formatted for a locale (German "2,5"), counting marks, the key figures, the checks and the
/// provenance. Pure, so tests can check what the screen shows; the words stay `ReportText` and
/// resources, which the app localizes.
public struct ReportPresentation: Sendable, Equatable {
    /// D-43 counting marks.
    public enum Mark: Sendable, Hashable {
        /// Nothing to say.
        case none
        /// Counted: an accent dot.
        case counted
        /// Counted more than once: the dot and "×2".
        case countedTwice
        /// Not counted: in parentheses.
        case notCounted
    }

    /// A formatted value with its state.
    public struct Value: Sendable, Equatable {
        /// The number in the locale's format; `nil` while there is no basis yet (never 0).
        public var text: String?
        /// `nil` while there is no basis yet.
        public var state: ValueState?
        public var mark: Mark

        public init(text: String?, state: ValueState?, mark: Mark = .none) {
            self.text = text
            self.state = state
            self.mark = mark
        }
    }

    public struct Cell: Sendable, Equatable, Identifiable {
        /// Unique in the report: section, row and column.
        public var id: String
        public var row: ReportText
        public var column: ReportText
        public var value: Value
        public var details: [ReportNote]
        /// Set when the user may assume this value (D-04).
        public var assumption: ReportAssumption?
    }

    public struct Row: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: ReportText
        public var note: ReportText?
        /// One per column; `nil` where the row has no value (e.g. a half-year not taken).
        public var cells: [Cell?]
    }

    /// A labelled figure, e.g. "377 of 600".
    public struct Figure: Sendable, Equatable {
        public var label: ReportText
        public var value: Value
        /// The maximum, formatted; `nil` if the figure has none.
        public var outOf: String?
    }

    public struct Section: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: ReportText
        /// Empty for a section that is only figures.
        public var columns: [ReportText]
        public var rows: [Row]
        public var totals: [Figure]

        /// Shown as a grid.
        public var hasGrid: Bool { !columns.isEmpty && !rows.isEmpty }
    }

    public struct Check: Sendable, Equatable, Identifiable {
        public var id: String
        public var status: PassCheck.Status
        public var explanation: LocalizedStringResource
        public var ruleRefs: [String]
    }

    /// How many checks passed, failed or are still open.
    public struct CheckCounts: Sendable, Hashable {
        public var passed: Int
        public var failed: Int
        public var open: Int
    }

    public var headline: Figure
    /// The last figure with a maximum of each section, other than the headline, e.g. each
    /// block's result and the total.
    public var keyFigures: [Figure]
    public var sections: [Section]
    public var checks: [Check]
    public var checkCounts: CheckCounts
    public var provenance: Provenance
    public var method: [ReportNote]

    public init(_ report: QualificationReport, scale: GradeScale, locale: Locale) {
        func figure(_ value: ReportValue) -> Figure {
            Figure(
                label: value.label,
                value: Self.value(value.amount, state: value.state, scale: scale, locale: locale),
                outOf: value.outOf.map { Self.integer($0, locale: locale) })
        }

        headline = figure(report.headline)
        keyFigures = report.sections.compactMap { section in
            section.totals.last { $0.outOf != nil && $0 != report.headline }.map(figure)
        }
        sections = report.sections.map { section in
            Section(
                id: section.id, title: section.title, columns: section.columns,
                rows: section.rows.map { row in
                    Row(
                        id: row.id, label: row.label, note: row.note,
                        cells: row.cells.enumerated().map { column, cell in
                            cell.map { cell in
                                Cell(
                                    id: "\(section.id)|\(row.id)|\(column)", row: row.label,
                                    column: column < section.columns.count ? section.columns[column] : .verbatim(""),
                                    value: Self.value(
                                        cell.amount, state: cell.state, mark: Self.mark(cell), scale: scale,
                                        locale: locale),
                                    details: cell.details, assumption: cell.assumption)
                            }
                        })
                },
                totals: section.totals.map(figure))
        }
        checks = report.checks.map {
            Check(id: $0.id, status: $0.status, explanation: $0.explanation, ruleRefs: $0.ruleRefs)
        }
        checkCounts = CheckCounts(
            passed: report.checks.count { $0.status == .passed },
            failed: report.checks.count { $0.status == .failed },
            open: report.checks.count { $0.status == .open })
        provenance = report.provenance
        method = report.method
    }

    /// The cell with this id, if any.
    public func cell(_ id: String) -> Cell? {
        for section in sections {
            for row in section.rows {
                for case let cell? in row.cells where cell.id == id { return cell }
            }
        }
        return nil
    }

    // MARK: Formatting

    /// A missing amount has no text and no state, whatever state the report gave it.
    static func value(
        _ amount: ReportAmount, state: ValueState, mark: Mark = .none, scale: GradeScale, locale: Locale
    ) -> Value {
        guard let text = text(amount, scale: scale, locale: locale) else {
            return Value(text: nil, state: nil, mark: mark)
        }
        return Value(text: text, state: state, mark: mark)
    }

    /// Numbers via formatters, never concatenation (German decimal comma); decimals are
    /// rounded half up exactly.
    public static func text(_ amount: ReportAmount, scale: GradeScale, locale: Locale) -> String? {
        switch amount {
        case .grade(let grade): scale.format(grade, locale: locale)
        case .points(let points): integer(points, locale: locale)
        case .decimal(let value, let digits): GradeEstimate(value).formatted(fractionDigits: digits, locale: locale)
        case .missing: nil
        }
    }

    static func integer(_ number: Int, locale: Locale) -> String {
        number.formatted(.number.locale(locale).grouping(.never))
    }

    static func mark(_ cell: ReportCell) -> Mark {
        switch cell.counting {
        case .counted: cell.multiplier > 1 ? .countedTwice : .counted
        case .notCounted: .notCounted
        case .notApplicable: .none
        }
    }
}

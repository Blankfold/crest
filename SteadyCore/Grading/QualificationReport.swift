import Foundation

/// A profile's overall result, in a generic form that one generic view can render
/// (PLAN §5.4, §7.3). Built fresh from the workspace each time; never stored (§5.1).
public struct QualificationReport: Sendable, Equatable {
    /// The one number that matters, e.g. the final average.
    public var headline: ReportValue
    public var sections: [ReportSection]
    public var checks: [PassCheck]
    public var provenance: Provenance
    /// "How this is calculated" (§7.3): the steps of the calculation in plain words, with the
    /// figures of this report where they are known.
    public var method: [ReportNote]

    public init(
        headline: ReportValue, sections: [ReportSection], checks: [PassCheck], provenance: Provenance,
        method: [ReportNote] = []
    ) {
        self.headline = headline
        self.sections = sections
        self.checks = checks
        self.provenance = provenance
        self.method = method
    }
}

/// A sentence of a report with the profile's rule identifiers it rests on, e.g. why a course
/// counts (D-05) or one step of "How this is calculated".
public struct ReportNote: Sendable, Equatable {
    public var text: ReportText
    /// The profile's rule identifiers, e.g. "R-10".
    public var ruleRefs: [String]

    public init(_ text: ReportText, ruleRefs: [String] = []) {
        self.text = text
        self.ruleRefs = ruleRefs
    }
}

/// A value of a report the user may assume themselves, e.g. a course that has no grade yet
/// (D-04 override). The key is the profile's own; the app hands it back unchanged
/// (`GradingProfile.applyingAssumption`).
public struct ReportAssumption: Sendable, Hashable {
    public var key: String
    /// The user's value; `nil` while the report uses its automatic one.
    public var value: GradeValue?

    public init(key: String, value: GradeValue?) {
        self.key = key
        self.value = value
    }
}

/// How sure a value is (D-43). Each state has its own typography, not its own color.
public enum ValueState: Sendable, Hashable {
    /// Entered from an official document.
    case official
    /// Computed from graded work of an unfinished term ("≈").
    case estimate
    /// Assumed for the future (italic, dotted underline).
    case projected

    /// The least certain of `states` (official, then estimate, then projected): the state of a
    /// figure computed from them. `.official` when there are none.
    public static func weakest(_ states: some Sequence<ValueState>) -> ValueState {
        var weakest = ValueState.official
        for state in states {
            switch state {
            case .projected: return .projected
            case .estimate: weakest = .estimate
            case .official: break
            }
        }
        return weakest
    }
}

/// A number in a report.
public enum ReportAmount: Sendable, Hashable {
    /// A value on the profile's scale.
    case grade(GradeValue)
    /// Whole points of a calculation, e.g. a block total.
    case points(Int)
    /// An exact value shown with a fixed number of decimals, e.g. an average "2,5".
    case decimal(Rational, fractionDigits: Int)
    /// No basis yet (shown as such, never as 0).
    case missing
}

/// Text that is either localized (labels the profile defines) or user data shown as is
/// (subject names).
public enum ReportText: Sendable, Equatable {
    case localized(LocalizedStringResource)
    case verbatim(String)
}

/// A labelled figure, e.g. a block total "377 of 600".
public struct ReportValue: Sendable, Equatable {
    public var label: ReportText
    public var amount: ReportAmount
    public var state: ValueState
    /// The maximum, if the figure has one.
    public var outOf: Int?

    public init(label: ReportText, amount: ReportAmount, state: ValueState, outOf: Int? = nil) {
        self.label = label
        self.amount = amount
        self.state = state
        self.outOf = outOf
    }
}

/// A block of the report: a grid of rows (usually subjects) × columns (usually terms),
/// plus its totals.
public struct ReportSection: Sendable, Equatable, Identifiable {
    public var id: String
    public var title: ReportText
    public var columns: [ReportText]
    public var rows: [ReportRow]
    public var totals: [ReportValue]

    public init(
        id: String, title: ReportText, columns: [ReportText], rows: [ReportRow],
        totals: [ReportValue]
    ) {
        self.id = id
        self.title = title
        self.columns = columns
        self.rows = rows
        self.totals = totals
    }
}

public struct ReportRow: Sendable, Equatable, Identifiable {
    public var id: String
    public var label: ReportText
    /// A short remark next to the label, e.g. "×2" for a doubled subject.
    public var note: ReportText?
    /// One per column; `nil` where the row has no value in that column.
    public var cells: [ReportCell?]

    public init(id: String, label: ReportText, note: ReportText? = nil, cells: [ReportCell?]) {
        self.id = id
        self.label = label
        self.note = note
        self.cells = cells
    }
}

public struct ReportCell: Sendable, Equatable {
    public enum Counting: Sendable, Hashable {
        /// Part of the result (accent marker).
        case counted
        /// Not part of the result (shown in parentheses).
        case notCounted
        /// The question doesn't apply to this cell.
        case notApplicable
    }

    public var amount: ReportAmount
    public var state: ValueState
    public var counting: Counting
    /// How many times the value counts, e.g. 2 for a doubled course.
    public var multiplier: Int
    /// Where the value comes from and why it counts or not (D-05), in plain words.
    public var details: [ReportNote]
    /// Set when the user may assume this value themselves (D-04).
    public var assumption: ReportAssumption?

    public init(
        amount: ReportAmount, state: ValueState, counting: Counting, multiplier: Int = 1,
        details: [ReportNote] = [], assumption: ReportAssumption? = nil
    ) {
        self.amount = amount
        self.state = state
        self.counting = counting
        self.multiplier = multiplier
        self.details = details
        self.assumption = assumption
    }
}

/// One pass condition with a plain-language explanation and the rule IDs it rests on.
public struct PassCheck: Sendable, Equatable, Identifiable {
    public enum Status: Sendable, Hashable {
        case passed
        case failed
        /// Not decidable yet (values missing).
        case open
    }

    public var id: String
    public var status: Status
    public var explanation: LocalizedStringResource
    /// The profile's rule identifiers, e.g. "R-12".
    public var ruleRefs: [String]

    public init(id: String, status: Status, explanation: LocalizedStringResource, ruleRefs: [String]) {
        self.id = id
        self.status = status
        self.explanation = explanation
        self.ruleRefs = ruleRefs
    }
}

/// How much of a report rests on unofficial or missing values (the provenance banner, §7.3).
public struct Provenance: Sendable, Hashable {
    public enum Kind: Sendable, Hashable {
        case official
        case containsEstimates
        case containsProjections
        /// Some values have no basis yet, so parts of the report are open.
        case incomplete
    }

    public var estimateCount: Int
    public var projectedCount: Int
    /// Values with no basis yet (shown as such, never as 0).
    public var missingCount: Int

    public init(estimateCount: Int, projectedCount: Int, missingCount: Int = 0) {
        self.estimateCount = estimateCount
        self.projectedCount = projectedCount
        self.missingCount = missingCount
    }

    /// Counts the states of the values a report rests on; `nil` is a value with no basis yet.
    public init(states: some Sequence<ValueState?>) {
        var estimates = 0, projected = 0, missing = 0
        for state in states {
            switch state {
            case .official: break
            case .estimate: estimates += 1
            case .projected: projected += 1
            case nil: missing += 1
            }
        }
        self.init(estimateCount: estimates, projectedCount: projected, missingCount: missing)
    }

    /// The weakest state present: missing values outrank projections, which outrank estimates.
    public var kind: Kind {
        if missingCount > 0 { return .incomplete }
        if projectedCount > 0 { return .containsProjections }
        if estimateCount > 0 { return .containsEstimates }
        return .official
    }
}

/// A problem with the setup, e.g. a missing compulsory exam subject.
public struct SetupIssue: Sendable, Equatable {
    public enum Severity: Sendable, Hashable {
        /// The setup breaks a rule or can't be calculated.
        case error
        case warning
    }

    public var severity: Severity
    public var message: LocalizedStringResource
    public var ruleRefs: [String]
    public var subjectIDs: [SubjectID]
    /// The setup can't be finished while this stands (§7.1). The profile decides which of its
    /// errors are that serious.
    public var blocksSetup: Bool

    public init(
        severity: Severity, message: LocalizedStringResource, ruleRefs: [String],
        subjectIDs: [SubjectID] = [], blocksSetup: Bool = false
    ) {
        self.severity = severity
        self.message = message
        self.ruleRefs = ruleRefs
        self.subjectIDs = subjectIDs
        self.blocksSetup = blocksSetup
    }
}

import Foundation

/// A computed, unofficial grade value (an estimate or a projection). A separate type so it can
/// never be mistaken for an official `GradeValue` (PLAN §5.3, D-43).
///
/// Exact (`Rational`). Deliberately not `Codable`: derived values are never stored (§5.1).
public struct GradeEstimate: Sendable, Hashable {
    public let value: Rational

    public init(_ value: Rational) {
        self.value = value
    }

    /// An official numeric grade viewed as an estimate input, e.g. when averaging official
    /// and estimated values together. `nil` for symbols.
    public init?(_ grade: GradeValue) {
        guard let value = grade.numericValue else { return nil }
        self.value = value
    }

    /// Display only (D-22).
    public var displayValue: Double { value.doubleValue }

    /// Display only: the value with a fixed number of decimals, rounded half up exactly, in the
    /// locale's format ("9,4" in German). D-03 shows estimates with one decimal.
    public func formatted(fractionDigits: Int = 1, locale: Locale) -> String {
        var scale = 1
        for _ in 0..<max(fractionDigits, 0) { scale *= 10 }
        let exact = value.multiplied(by: Rational(scale)).flatMap { try? $0.roundedHalfUp() }
        let shown = exact.map { Double($0) / Double(scale) } ?? displayValue
        return shown.formatted(
            .number.locale(locale).grouping(.never).precision(.fractionLength(max(fractionDigits, 0))))
    }
}

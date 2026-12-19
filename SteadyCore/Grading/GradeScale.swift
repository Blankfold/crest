import Foundation

/// Why a `GradeScale` could not be built.
public enum GradeScaleError: Error, Sendable, Equatable {
    case emptyRange
    case nonPositiveStep
    /// The range is not a whole number of steps.
    case stepDoesNotDivideRange
    case emptySymbols
    case duplicateSymbols
}

/// The set of valid grades of a grading profile and what "better" means (PLAN §5.3).
public struct GradeScale: Sendable, Hashable {
    public enum Direction: Sendable, Hashable {
        case higherIsBetter
        case lowerIsBetter
    }

    /// The values of the scale in natural ascending order (numbers by size, symbols as listed).
    /// Which end is the best end is `direction`.
    public enum Domain: Sendable, Hashable {
        /// Whole numbers `min…max`, step 1 (points, school grades).
        case integers(ClosedRange<Int>)
        /// `min, min + step, …, max` (grades with decimals, percentages).
        case rationals(min: Rational, max: Rational, step: Rational)
        /// Ordered labels. For "higherIsBetter" the last is best, for "lowerIsBetter" the first.
        case symbols([String])
    }

    public let id: String
    public let domain: Domain
    public let direction: Direction

    public init(id: String, domain: Domain, direction: Direction) throws(GradeScaleError) {
        switch domain {
        case .integers(let range):
            guard range.lowerBound < range.upperBound else { throw .emptyRange }
        case .rationals(let min, let max, let step):
            guard min < max else { throw .emptyRange }
            guard step > .zero else { throw .nonPositiveStep }
            guard let span = max.subtracting(min), let steps = span.divided(by: step),
                steps.isInteger
            else { throw .stepDoesNotDivideRange }
        case .symbols(let symbols):
            guard symbols.count >= 2 else { throw .emptySymbols }
            guard Set(symbols).count == symbols.count else { throw .duplicateSymbols }
        }
        self.id = id
        self.domain = domain
        self.direction = direction
    }

    // MARK: Values

    /// Every valid value, ordered worst → best.
    public var values: [GradeValue] {
        let ascending = ascendingValues
        return direction == .higherIsBetter ? ascending : ascending.reversed()
    }

    private var ascendingValues: [GradeValue] {
        switch domain {
        case .integers(let range):
            return range.map { .integer($0) }
        case .rationals(let min, let max, let step):
            var result: [GradeValue] = []
            var current = min
            while current <= max {
                result.append(.rational(current))
                current += step
            }
            return result
        case .symbols(let symbols):
            return symbols.map { .symbol($0) }
        }
    }

    /// `true` if `value` is on this scale. The case must match the domain: `.integer` for an
    /// integer scale, `.rational` for a rational scale, `.symbol` for a symbol scale.
    public func isValid(_ value: GradeValue) -> Bool {
        switch (domain, value) {
        case (.integers(let range), .integer(let v)):
            return range.contains(v)
        case (.rationals(let min, let max, let step), .rational(let v)):
            guard v >= min, v <= max, let offset = v.subtracting(min),
                let steps = offset.divided(by: step)
            else { return false }
            return steps.isInteger
        case (.symbols(let symbols), .symbol(let v)):
            return symbols.contains(v)
        default:
            return false
        }
    }

    // MARK: Normalization (Insights only)

    /// Position on the scale from 0 (worst) to 1 (best). `nil` if the value is not on the scale.
    /// A `Double` by design: this is for Insights and charts, never an official result (D-22).
    public func normalized(_ value: GradeValue) -> Double? {
        guard isValid(value) else { return nil }
        let position: Rational
        switch (domain, value) {
        case (.integers(let range), .integer(let v)):
            position = Rational(v - range.lowerBound) / Rational(range.upperBound - range.lowerBound)
        case (.rationals(let min, let max, _), .rational(let v)):
            position = (v - min) / (max - min)
        case (.symbols(let symbols), .symbol(let v)):
            guard let index = symbols.firstIndex(of: v) else { return nil }
            position = Rational(index) / Rational(symbols.count - 1)
        default:
            return nil
        }
        let ascending = position.doubleValue
        return direction == .higherIsBetter ? ascending : 1 - ascending
    }

    /// The number on the scale at a normalized position (0 = worst, 1 = best), the inverse of
    /// `normalized` for scales made of numbers; `nil` for a scale of symbols. Normalization is
    /// linear, so the mean of normalized results maps to the mean of the grades. For Insights'
    /// display only (D-22).
    public func numericValue(atNormalized position: Double) -> Double? {
        let ascending = direction == .higherIsBetter ? position : 1 - position
        switch domain {
        case .integers(let range):
            return Double(range.lowerBound) + ascending * Double(range.upperBound - range.lowerBound)
        case .rationals(let min, let max, _):
            return min.doubleValue + ascending * (max - min).doubleValue
        case .symbols:
            return nil
        }
    }

    // MARK: Formatting

    /// A plain, locale-aware rendering: whole numbers without decimals, fractional values with
    /// as many decimals as the scale's step needs ("1,3" in German). Symbols are returned as is.
    /// Profile-specific labels (e.g. a points-to-grade legend) belong to the profile.
    public func format(_ value: GradeValue, locale: Locale) -> String {
        switch value {
        case .symbol(let symbol):
            return symbol
        case .integer(let number):
            return number.formatted(.number.locale(locale).grouping(.never))
        case .rational(let number):
            return number.doubleValue.formatted(
                .number.locale(locale).grouping(.never)
                    .precision(.fractionLength(fractionDigits)))
        }
    }

    /// Decimals needed to show every value of a rational scale exactly (at most 4).
    private var fractionDigits: Int {
        guard case .rationals(_, _, let step) = domain else { return 0 }
        var digits = 0
        var scaled = step
        while !scaled.isInteger, digits < 4 {
            scaled = scaled * Rational(10)
            digits += 1
        }
        return digits
    }
}

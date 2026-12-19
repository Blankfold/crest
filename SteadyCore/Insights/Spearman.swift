import Foundation

/// Spearman's rank correlation (PLAN §8): the Pearson correlation of the ranks, ties given
/// their average rank.
///
/// Which words the result earns depends on |ρ| against 0.2 and 0.4, and data can land exactly
/// on those lines (n = 10, Σd² = 132 gives exactly 0.2, but `1 - 6 * 132 / 990` in floating
/// point is 0.19999999999999996). So the strength is decided with integer arithmetic on
/// ρ² and the thresholds; `rho` is only for display and tests.
public struct Spearman: Sendable, Equatable {
    public enum Direction: Sendable, Equatable {
        /// More of x went along with more of y.
        case positive
        case negative
    }

    public enum Strength: Sendable, Equatable {
        case none
        case weak
        case clear
    }

    public let count: Int
    /// 0 when either side has no spread (all values tied): the correlation is undefined and
    /// reads as "no clear link".
    public let rho: Double
    public let direction: Direction?
    public let strength: Strength

    /// - Precondition: `x` and `y` have the same length. Fewer than two pairs give no link.
    public init(x: [Double], y: [Double]) {
        precondition(x.count == y.count, "Spearman needs pairs")
        count = x.count
        guard count >= 2 else {
            (rho, direction, strength) = (0, nil, .none)
            return
        }
        // Ranks doubled, so averages of ties stay whole numbers.
        let rx = Self.doubledRanks(x), ry = Self.doubledRanks(y)
        let n = count
        let sums = (
            x: rx.reduce(0, +), y: ry.reduce(0, +),
            xx: zip(rx, rx).reduce(0) { $0 + $1.0 * $1.1 },
            yy: zip(ry, ry).reduce(0) { $0 + $1.0 * $1.1 },
            xy: zip(rx, ry).reduce(0) { $0 + $1.0 * $1.1 })
        // n² times covariance and variances.
        let cxy = n * sums.xy - sums.x * sums.y
        let cxx = n * sums.xx - sums.x * sums.x
        let cyy = n * sums.yy - sums.y * sums.y
        guard cxx > 0, cyy > 0, cxy != 0 else {
            (rho, direction, strength) = (0, nil, .none)
            return
        }
        rho = Double(cxy) / (Double(cxx) * Double(cyy)).squareRoot()
        direction = cxy > 0 ? .positive : .negative
        if Self.atLeast(InsightsRules.clearLink, cxy: cxy, cxx: cxx, cyy: cyy) {
            strength = .clear
        } else if Self.atLeast(InsightsRules.weakLink, cxy: cxy, cxx: cxx, cyy: cyy) {
            strength = .weak
        } else {
            strength = .none
        }
    }

    /// Ranks from 1, ties sharing the average of the positions they cover, times two. Values
    /// that differ only by floating-point noise (`tieTolerance`) are tied.
    static func doubledRanks(_ values: [Double]) -> [Int] {
        let order = values.indices.sorted { values[$0] < values[$1] }
        var ranks = Array(repeating: 0, count: values.count)
        var start = 0
        while start < order.count {
            var end = start
            while end + 1 < order.count, values[order[end + 1]] - values[order[start]] <= tieTolerance { end += 1 }
            // Positions start+1 … end+1 average to (start + end + 2) / 2.
            for position in start...end { ranks[order[position]] = start + end + 2 }
            start = end + 1
        }
        return ranks
    }

    /// Study times are seconds and results run 0…1, so real differences are far larger.
    private static let tieTolerance = 1e-9

    /// |cxy| / √(cxx·cyy) ≥ threshold, i.e. cxy² · den² ≥ num² · cxx · cyy. If the products
    /// overflow `Int` (hundreds of exams) the same comparison is made in floating point.
    private static func atLeast(_ threshold: Rational, cxy: Int, cxx: Int, cyy: Int) -> Bool {
        let num = threshold.numerator, den = threshold.denominator
        func product(_ factors: Int...) -> Int? {
            var result = 1
            for factor in factors {
                let (value, overflow) = result.multipliedReportingOverflow(by: factor)
                if overflow { return nil }
                result = value
            }
            return result
        }
        if let left = product(cxy, cxy, den, den), let right = product(num, num, cxx, cyy) {
            return left >= right
        }
        let t = threshold.doubleValue
        return Double(cxy).magnitude >= t * (Double(cxx) * Double(cyy)).squareRoot()
    }
}

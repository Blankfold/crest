/// An exact fraction of two `Int`s (PLAN D-22).
///
/// Invariants, enforced by every initializer and by decoding:
/// - the denominator is positive,
/// - numerator and denominator are coprime (zero is `0/1`),
///
/// so two equal values always have the same representation and `==`/`hash` are exact.
///
/// Arithmetic comes in two forms: the `adding`/`subtracting`/`multiplied`/`divided` methods return
/// `nil` on overflow (or division by zero); the `+ - * /` operators are conveniences that trap in
/// that case. Official calculations work with small numbers, so a trap means a programming error.
/// Comparison never overflows (it uses 128-bit products).
public struct Rational: Sendable, Hashable {
    public let numerator: Int
    public let denominator: Int

    public static let zero = Rational(unchecked: 0, 1)
    public static let one = Rational(unchecked: 1, 1)

    /// Creates `numerator / denominator` in lowest terms. `nil` if the denominator is zero
    /// or the normalized value does not fit in an `Int`.
    public init?(_ numerator: Int, _ denominator: Int) {
        guard denominator != 0 else { return nil }
        guard let normalized = Rational.normalize(numerator, denominator) else { return nil }
        self = normalized
    }

    public init(_ integer: Int) {
        self.init(unchecked: integer, 1)
    }

    /// For values already known to be normalized.
    private init(unchecked numerator: Int, _ denominator: Int) {
        self.numerator = numerator
        self.denominator = denominator
    }

    private static func normalize(_ n: Int, _ d: Int) -> Rational? {
        if n == 0 { return Rational(unchecked: 0, 1) }
        var n = n, d = d
        if d < 0 {
            guard n != Int.min, d != Int.min else { return nil }
            n = -n
            d = -d
        }
        let g = gcd(n.magnitude, UInt(d))
        // g divides d (an Int > 0), so g fits in an Int. Dividing n (possibly Int.min) is safe
        // unless g == 1 and n == Int.min, which is a valid numerator.
        let gi = Int(g)
        return Rational(unchecked: n / gi, d / gi)
    }

    private static func gcd(_ a: UInt, _ b: UInt) -> UInt {
        var a = a, b = b
        while b != 0 { (a, b) = (b, a % b) }
        return a
    }

    // MARK: Properties

    public var isZero: Bool { numerator == 0 }
    public var isInteger: Bool { denominator == 1 }
    public var isNegative: Bool { numerator < 0 }

    /// Display and statistics only. Never use in an official calculation (D-22).
    public var doubleValue: Double { Double(numerator) / Double(denominator) }

    // MARK: Checked arithmetic (nil on overflow or division by zero)

    public func adding(_ other: Rational) -> Rational? {
        // a/b + c/d with g = gcd(b, d): (a·(d/g) + c·(b/g)) / (b/g · d)
        let g = Int(Rational.gcd(UInt(denominator), UInt(other.denominator)))
        let bg = denominator / g
        let dg = other.denominator / g
        let (l, o1) = numerator.multipliedReportingOverflow(by: dg)
        let (r, o2) = other.numerator.multipliedReportingOverflow(by: bg)
        let (sum, o3) = l.addingReportingOverflow(r)
        let (den, o4) = bg.multipliedReportingOverflow(by: other.denominator)
        guard !(o1 || o2 || o3 || o4) else { return nil }
        return Rational.normalize(sum, den)
    }

    public func subtracting(_ other: Rational) -> Rational? {
        guard let negated = other.negated else { return nil }
        return adding(negated)
    }

    public func multiplied(by other: Rational) -> Rational? {
        // Cross-cancel first to keep intermediates small.
        let g1 = Int(Rational.gcd(numerator.magnitude, UInt(other.denominator)))
        let g2 = Int(Rational.gcd(other.numerator.magnitude, UInt(denominator)))
        // A zero numerator makes gcd == denominator of the other side; still a valid divisor (> 0).
        let n1 = numerator / g1, d2 = other.denominator / g1
        let n2 = other.numerator / g2, d1 = denominator / g2
        let (n, o1) = n1.multipliedReportingOverflow(by: n2)
        let (d, o2) = d1.multipliedReportingOverflow(by: d2)
        guard !(o1 || o2) else { return nil }
        return Rational.normalize(n, d)
    }

    public func divided(by other: Rational) -> Rational? {
        guard let inverse = other.reciprocal else { return nil }
        return multiplied(by: inverse)
    }

    /// `nil` for zero (or if the sign flip overflows).
    public var reciprocal: Rational? {
        guard numerator != 0 else { return nil }
        return Rational(denominator, numerator)
    }

    /// `nil` only for `Int.min` as numerator.
    public var negated: Rational? {
        guard numerator != Int.min else { return nil }
        return Rational(unchecked: -numerator, denominator)
    }

    /// `nil` only for `Int.min` as numerator.
    public var absoluteValue: Rational? {
        numerator < 0 ? negated : self
    }

    // MARK: Trapping operators

    public static func + (lhs: Rational, rhs: Rational) -> Rational {
        guard let r = lhs.adding(rhs) else { fatalError("Rational overflow: \(lhs) + \(rhs)") }
        return r
    }

    public static func - (lhs: Rational, rhs: Rational) -> Rational {
        guard let r = lhs.subtracting(rhs) else { fatalError("Rational overflow: \(lhs) - \(rhs)") }
        return r
    }

    public static func * (lhs: Rational, rhs: Rational) -> Rational {
        guard let r = lhs.multiplied(by: rhs) else { fatalError("Rational overflow: \(lhs) * \(rhs)") }
        return r
    }

    public static func / (lhs: Rational, rhs: Rational) -> Rational {
        guard let r = lhs.divided(by: rhs) else {
            fatalError("Rational overflow or division by zero: \(lhs) / \(rhs)")
        }
        return r
    }

    public static prefix func - (value: Rational) -> Rational {
        guard let r = value.negated else { fatalError("Rational overflow: -\(value)") }
        return r
    }

    public static func += (lhs: inout Rational, rhs: Rational) { lhs = lhs + rhs }
    public static func -= (lhs: inout Rational, rhs: Rational) { lhs = lhs - rhs }
    public static func *= (lhs: inout Rational, rhs: Rational) { lhs = lhs * rhs }
    public static func /= (lhs: inout Rational, rhs: Rational) { lhs = lhs / rhs }
}

// MARK: - Comparison (overflow-free)

extension Rational: Comparable {
    public static func < (lhs: Rational, rhs: Rational) -> Bool {
        // Denominators are positive, so a/b < c/d  <=>  a·d < c·b, compared in 128 bits.
        let l = lhs.numerator.multipliedFullWidth(by: rhs.denominator)
        let r = rhs.numerator.multipliedFullWidth(by: lhs.denominator)
        if l.high != r.high { return l.high < r.high }
        return l.low < r.low
    }
}

// MARK: - Literals, description

extension Rational: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int) {
        self.init(value)
    }
}

extension Rational: CustomStringConvertible {
    /// Debug form, "3/2" or "3". Not for display to users (use a locale-aware formatter).
    public var description: String {
        denominator == 1 ? "\(numerator)" : "\(numerator)/\(denominator)"
    }
}

// MARK: - Codable ({"n": 1, "d": 2})

extension Rational: Codable {
    private enum CodingKeys: String, CodingKey { case n, d }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let n = try c.decode(Int.self, forKey: .n)
        let d = try c.decode(Int.self, forKey: .d)
        guard d > 0 else {
            throw DecodingError.dataCorruptedError(
                forKey: .d, in: c, debugDescription: "Rational denominator must be positive, got \(d)")
        }
        guard let value = Rational(n, d) else {
            throw DecodingError.dataCorruptedError(
                forKey: .n, in: c, debugDescription: "Rational \(n)/\(d) does not fit")
        }
        self = value
    }

    /// Always written in lowest terms.
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(numerator, forKey: .n)
        try c.encode(denominator, forKey: .d)
    }
}

// MARK: - Sums

extension Sequence<Rational> {
    /// Exact sum, `nil` on overflow.
    public func checkedSum() -> Rational? {
        var total = Rational.zero
        for value in self {
            guard let next = total.adding(value) else { return nil }
            total = next
        }
        return total
    }
}

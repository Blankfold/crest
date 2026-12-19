import Foundation

/// An official grade, stored exactly as the grading profile's scale defines it (PLAN §5.1, §5.3).
/// Never converted for storage; conversion happens only for display and for Insights.
public enum GradeValue: Sendable, Hashable {
    /// Whole-number scales, e.g. points or school grades.
    case integer(Int)
    /// Fractional scales, e.g. 1,3 or 87,5 %.
    case rational(Rational)
    /// Ordered labels, e.g. "A"…"F". The order comes from the scale.
    case symbol(String)

    /// The numeric value, or `nil` for a symbol.
    public var numericValue: Rational? {
        switch self {
        case .integer(let value): Rational(value)
        case .rational(let value): value
        case .symbol: nil
        }
    }
}

// Stable stored form: {"type": "integer", "value": 5}. Written by hand on purpose: the
// synthesized form for enums with payloads ("_0" keys) is not something to commit to disk.
extension GradeValue: Codable {
    private enum CodingKeys: String, CodingKey { case type, value }
    private enum Kind: String, Codable { case integer, rational, symbol }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(Kind.self, forKey: .type) {
        case .integer: self = .integer(try c.decode(Int.self, forKey: .value))
        case .rational: self = .rational(try c.decode(Rational.self, forKey: .value))
        case .symbol: self = .symbol(try c.decode(String.self, forKey: .value))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .integer(let v):
            try c.encode(Kind.integer, forKey: .type)
            try c.encode(v, forKey: .value)
        case .rational(let v):
            try c.encode(Kind.rational, forKey: .type)
            try c.encode(v, forKey: .value)
        case .symbol(let v):
            try c.encode(Kind.symbol, forKey: .type)
            try c.encode(v, forKey: .value)
        }
    }
}

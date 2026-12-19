/// Why a rounding request was rejected.
public enum RoundingError: Error, Sendable, Equatable {
    /// Negative numerators are rejected: the official calculations never need them, and the
    /// meaning of "half up" for negative values would be a silent guess.
    case negativeNumerator
    case nonPositiveDenominator
}

/// `n / d` rounded to the nearest integer, with an exact `.5` rounded **up**, in exact integer
/// arithmetic (PLAN D-22). Official rounding always goes through this named function.
///
/// - `roundHalfUp(7, 2) == 4` (3.5), `roundHalfUp(5, 3) == 2` (1.67), `roundHalfUp(4, 3) == 1`.
/// - Throws for `n < 0` or `d <= 0`.
public func roundHalfUp(_ n: Int, _ d: Int) throws(RoundingError) -> Int {
    guard d > 0 else { throw .nonPositiveDenominator }
    guard n >= 0 else { throw .negativeNumerator }
    let quotient = n / d
    let remainder = n % d
    // remainder >= d / 2, written without doubling so it cannot overflow.
    // quotient + 1 cannot overflow: remainder > 0 implies d >= 2, so quotient <= Int.max / 2.
    return remainder >= d - remainder ? quotient + 1 : quotient
}

extension Rational {
    /// This value rounded to a whole number, `.5` up. Throws for negative values.
    public func roundedHalfUp() throws(RoundingError) -> Int {
        try roundHalfUp(numerator, denominator)
    }
}

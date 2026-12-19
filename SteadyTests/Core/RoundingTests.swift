import Testing
@testable import SteadyCore

@Suite struct RoundingTests {
    @Test(arguments: [
        // (n, d, expected)
        (0, 5, 0), (1, 5, 0), (2, 5, 0), (3, 5, 1), (5, 5, 1),
        (1, 2, 1), (3, 2, 2), (5, 2, 3), (7, 2, 4),        // exact .5 always up
        (1, 3, 0), (2, 3, 1), (4, 3, 1), (5, 3, 2),
        (4, 10, 0), (5, 10, 1), (15, 10, 2), (25, 10, 3),  // 2.5 -> 3, not banker's rounding
        (18120, 48, 378),                                   // 377.5 exactly -> 378
        (18119, 48, 377), (18121, 48, 378),
        (7, 1, 7), (0, 1, 0),
    ])
    func knownValues(n: Int, d: Int, expected: Int) throws {
        #expect(try roundHalfUp(n, d) == expected)
    }

    @Test func matchesIntegerReferenceFormulaExhaustively() throws {
        // round-half-up(n/d) == floor((2n + d) / (2d)) for n >= 0, d > 0.
        for d in 1...60 {
            for n in 0...600 {
                #expect(try roundHalfUp(n, d) == (2 * n + d) / (2 * d), "n=\(n) d=\(d)")
            }
        }
    }

    @Test func extremeValuesDoNotOverflow() throws {
        #expect(try roundHalfUp(Int.max, 1) == Int.max)
        #expect(try roundHalfUp(Int.max, 2) == 1 << 62)       // (2^63 - 1) / 2 = 2^62 - .5 -> 2^62
        #expect(try roundHalfUp(Int.max - 1, Int.max) == 1)   // just under 1 rounds up
        #expect(try roundHalfUp(1, Int.max) == 0)
        #expect(try roundHalfUp(Int.max / 2, Int.max) == 0)   // just under .5
        #expect(try roundHalfUp(Int.max / 2 + 1, Int.max) == 1)
    }

    @Test func negativeNumeratorsAreRejected() {
        #expect(throws: RoundingError.negativeNumerator) { try roundHalfUp(-1, 2) }
        #expect(throws: RoundingError.negativeNumerator) { try roundHalfUp(Int.min, 3) }
    }

    @Test func nonPositiveDenominatorsAreRejected() {
        #expect(throws: RoundingError.nonPositiveDenominator) { try roundHalfUp(1, 0) }
        #expect(throws: RoundingError.nonPositiveDenominator) { try roundHalfUp(1, -2) }
        #expect(throws: RoundingError.nonPositiveDenominator) { try roundHalfUp(-1, 0) }
    }

    @Test func roundingARational() throws {
        #expect(try Rational(7, 2)!.roundedHalfUp() == 4)
        #expect(try Rational(10, 3)!.roundedHalfUp() == 3)
        #expect(try Rational(0).roundedHalfUp() == 0)
        #expect(throws: RoundingError.negativeNumerator) { try Rational(-1, 2)!.roundedHalfUp() }
    }
}

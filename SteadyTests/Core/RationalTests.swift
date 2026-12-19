import Foundation
import Testing
@testable import SteadyCore

@Suite struct RationalTests {
    // MARK: Normalization

    @Test func normalizesToLowestTermsWithPositiveDenominator() throws {
        let half = try #require(Rational(1, 2))
        #expect(Rational(2, 4) == half)
        #expect(Rational(-3, -6) == half)
        #expect(Rational(3, -6) == Rational(-1, 2))
        #expect(Rational(0, 7) == Rational.zero)
        #expect(Rational(0, -7)?.denominator == 1)
        #expect(Rational(6, 3) == Rational(2))
        #expect(Rational(6, 3)?.isInteger == true)
    }

    @Test func zeroDenominatorIsRejected() {
        #expect(Rational(1, 0) == nil)
        #expect(Rational(0, 0) == nil)
    }

    @Test func extremeValues() throws {
        let min = try #require(Rational(Int.min, 1))
        #expect(min.numerator == Int.min)
        #expect(min.negated == nil)
        #expect(Rational(Int.min, -1) == nil)
        #expect(Rational(Int.min, 2) == Rational(Int.min / 2, 1))
        #expect(Rational(Int.max, Int.max) == Rational.one)
    }

    @Test func integerLiteral() {
        let three: Rational = 3
        #expect(three == Rational(3))
        let half: Rational = 1 / 2
        #expect(half == Rational(1, 2))
    }

    // MARK: Exact arithmetic

    @Test func fractionsAddExactly() throws {
        let third = try #require(Rational(1, 3))
        #expect(third + third + third == .one)
        #expect(Rational(1, 3)! + Rational(1, 6)! == Rational(1, 2)!)
        // 0.1 + 0.2 is the classic Double failure; as fractions it is exact.
        #expect(Rational(1, 10)! + Rational(2, 10)! == Rational(3, 10)!)
        #expect(Rational(1, 2)! - Rational(1, 3)! == Rational(1, 6)!)
        #expect(Rational(1, 3)! - Rational(1, 2)! == Rational(-1, 6)!)
    }

    @Test func multiplicationAndDivision() {
        #expect(Rational(2, 3)! * Rational(3, 4)! == Rational(1, 2)!)
        #expect(Rational(2, 3)! / Rational(4, 9)! == Rational(3, 2)!)
        #expect(Rational(-2, 3)! * Rational(-3, 2)! == .one)
        #expect(Rational(0) * Rational(5, 7)! == .zero)
        #expect(Rational(5, 7)! * .zero == .zero)
        #expect(-Rational(1, 2)! == Rational(-1, 2)!)
    }

    @Test func divisionByZeroIsNil() {
        #expect(Rational(1, 2)!.divided(by: .zero) == nil)
        #expect(Rational.zero.reciprocal == nil)
        #expect(Rational(-2, 3)!.reciprocal == Rational(-3, 2)!)
    }

    @Test func weightedMeanIsExact() throws {
        // grades 9, 8, 7 with weights 1, 1/2, 1 -> (9 + 4 + 7) / (5/2) = 8 exactly.
        let weights: [Rational] = [1, Rational(1, 2)!, 1]
        let grades: [Rational] = [9, 8, 7]
        let weighted = try #require(zip(grades, weights).map { $0 * $1 }.checkedSum())
        let totalWeight = try #require(weights.checkedSum())
        #expect(weighted == Rational(20))
        #expect(totalWeight == Rational(5, 2)!)
        #expect(weighted / totalWeight == Rational(8))
        // An uneven case stays a fraction: (9 + 4) / (3/2) = 26/3.
        #expect(Rational(13) / Rational(3, 2)! == Rational(26, 3)!)
    }

    // MARK: Overflow

    @Test func overflowIsDetected() throws {
        let max = Rational(Int.max)
        #expect(max.adding(.one) == nil)
        #expect(max.multiplied(by: 2) == nil)
        #expect(Rational(Int.min).subtracting(.one) == nil)
        #expect(Rational(1, Int.max)!.multiplied(by: Rational(1, Int.max)!) == nil)
        #expect(Rational(1, Int.max)!.adding(Rational(1, Int.max - 1)!) == nil)
        #expect([max, .one].checkedSum() == nil)
    }

    @Test func crossCancellationAvoidsFalseOverflow() {
        // The naive product big · 3 overflows an Int; cancelling first gives exactly 1.
        let big = Int.max - 1
        #expect(Rational(big, 3)!.multiplied(by: Rational(3, big)!) == .one)
        #expect(Rational(big, 3)!.divided(by: Rational(big, 3)!) == .one)
    }

    @Test func sameLargeDenominatorAddsWithoutOverflow() {
        let d = Int.max
        #expect(Rational(1, d)!.adding(Rational(1, d)!) == Rational(2, d))
        #expect(Rational(d - 1, d)!.adding(Rational(1, d)!) == .one)
    }

    // MARK: Comparison

    @Test func ordering() {
        #expect(Rational(1, 3)! < Rational(1, 2)!)
        #expect(Rational(-1, 2)! < Rational(-1, 3)!)
        #expect(Rational(-1, 2)! < .zero)
        #expect(Rational(2, 4)! == Rational(1, 2)!)
        #expect(!(Rational(1, 2)! < Rational(1, 2)!))
        #expect([Rational(3, 2)!, 1, Rational(-1, 2)!, 0].sorted() == [Rational(-1, 2)!, 0, 1, Rational(3, 2)!])
    }

    @Test func comparisonIsExactWhereProductsOverflow() {
        let n = Int.max
        // n/(n-1) < (n-1)/(n-2) because n(n-2) = (n-1)² - 1. Differs only at ~126 bits.
        let a = Rational(n, n - 1)!
        let b = Rational(n - 1, n - 2)!
        #expect(a < b)
        #expect(!(b < a))
        #expect(Rational(Int.min, 1)! < Rational(Int.max, 1)!)
        #expect(Rational(Int.min, 1)! < Rational(Int.min + 1, 1)!)
        #expect(Rational(Int.min, Int.max)! < Rational(-1, 1)!)
    }

    // MARK: Properties (seeded)

    @Test func algebraicPropertiesOnRandomValues() throws {
        var rng = SeededGenerator(seed: 0x57EA_D1)
        func random() -> Rational {
            Rational(Int.random(in: -400...400, using: &rng), Int.random(in: 1...60, using: &rng))!
        }
        for _ in 0..<2000 {
            let a = random(), b = random(), c = random()
            #expect(a + b == b + a)
            #expect(a * b == b * a)
            #expect((a + b) - b == a)
            #expect(a * (b + c) == a * b + a * c)
            if !b.isZero { #expect((a * b) / b == a) }
            // Normalization invariants.
            let sum = a + b
            #expect(sum.denominator > 0)
            #expect(Rational(sum.numerator, sum.denominator) == sum)
            // Order agrees with Double for values this small.
            if a != b { #expect((a < b) == (a.doubleValue < b.doubleValue)) }
        }
    }

    // MARK: Codable

    @Test func codableRoundTripAndWireFormat() throws {
        let value = Rational(-7, 3)!
        let data = try JSONCoding.makeEncoder().encode(value)
        #expect(String(decoding: data, as: UTF8.self).contains("\"n\" : -7"))
        #expect(try JSONCoding.makeDecoder().decode(Rational.self, from: data) == value)
    }

    @Test func decodingNormalizesAndRejectsBadDenominators() throws {
        let decoder = JSONCoding.makeDecoder()
        let reduced = try decoder.decode(Rational.self, from: Data(#"{"n":2,"d":4}"#.utf8))
        #expect(reduced == Rational(1, 2)!)
        for bad in [#"{"n":1,"d":0}"#, #"{"n":1,"d":-2}"#, #"{"n":1}"#] {
            #expect(throws: DecodingError.self) {
                try decoder.decode(Rational.self, from: Data(bad.utf8))
            }
        }
    }

    @Test func descriptionIsReadable() {
        #expect(Rational(3, 2)!.description == "3/2")
        #expect(Rational(4).description == "4")
    }
}

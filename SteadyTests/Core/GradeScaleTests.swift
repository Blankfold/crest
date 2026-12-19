import Foundation
import Testing
@testable import SteadyCore

@Suite struct GradeScaleTests {
    // 0...15, higher is better.
    let points = try! GradeScale(id: "test.points", domain: .integers(0...15), direction: .higherIsBetter)
    // 1...6, lower is better.
    let grades = try! GradeScale(id: "test.grades", domain: .integers(1...6), direction: .lowerIsBetter)
    // 1,0 ... 6,0 in steps of 0,1, lower is better.
    let decimals = try! GradeScale(
        id: "test.decimals",
        domain: .rationals(min: 1, max: 6, step: Rational(1, 10)!), direction: .lowerIsBetter)
    // A (best) ... F, lower index is better.
    let letters = try! GradeScale(
        id: "test.letters", domain: .symbols(["A", "B", "C", "D", "E", "F"]), direction: .lowerIsBetter)

    @Test func valuesAreOrderedWorstToBest() {
        #expect(points.values.count == 16)
        #expect(points.values.first == .integer(0))
        #expect(points.values.last == .integer(15))
        #expect(grades.values == (1...6).reversed().map { .integer($0) })
        #expect(decimals.values.count == 51)
        #expect(decimals.values.first == .rational(6))
        #expect(decimals.values.last == .rational(1))
        #expect(letters.values.first == .symbol("F"))
        #expect(letters.values.last == .symbol("A"))
    }

    @Test func validity() {
        #expect(points.isValid(.integer(0)))
        #expect(points.isValid(.integer(15)))
        #expect(!points.isValid(.integer(16)))
        #expect(!points.isValid(.integer(-1)))
        #expect(!points.isValid(.rational(5)))        // the case must match the domain
        #expect(!points.isValid(.symbol("5")))

        #expect(decimals.isValid(.rational(Rational(13, 10)!)))
        #expect(decimals.isValid(.rational(1)))
        #expect(decimals.isValid(.rational(6)))
        #expect(!decimals.isValid(.rational(Rational(27, 20)!)))   // 1,35 is between steps
        #expect(!decimals.isValid(.rational(Rational(9, 10)!)))
        #expect(!decimals.isValid(.rational(Rational(61, 10)!)))
        #expect(!decimals.isValid(.integer(3)))

        #expect(letters.isValid(.symbol("C")))
        #expect(!letters.isValid(.symbol("G")))
        #expect(!letters.isValid(.integer(3)))
    }

    @Test func everyListedValueIsValid() {
        for scale in [points, grades, decimals, letters] {
            #expect(scale.values.allSatisfy(scale.isValid), "\(scale.id)")
        }
    }

    @Test func normalizationHigherIsBetter() {
        #expect(points.normalized(.integer(0)) == 0)
        #expect(points.normalized(.integer(15)) == 1)
        #expect(points.normalized(.integer(3)) == 0.2)
        #expect(points.normalized(.integer(16)) == nil)
    }

    @Test func normalizationLowerIsBetter() {
        #expect(grades.normalized(.integer(1)) == 1)
        #expect(grades.normalized(.integer(6)) == 0)
        #expect(grades.normalized(.integer(2)) == 0.8)
        #expect(decimals.normalized(.rational(1)) == 1)
        #expect(decimals.normalized(.rational(6)) == 0)
        #expect(abs(decimals.normalized(.rational(Rational(7, 2)!))! - 0.5) < 1e-12)
        #expect(letters.normalized(.symbol("A")) == 1)
        #expect(letters.normalized(.symbol("F")) == 0)
        #expect(abs(letters.normalized(.symbol("C"))! - 0.6) < 1e-12)
        #expect(letters.normalized(.symbol("Z")) == nil)
    }

    @Test func normalizationIsMonotonicAlongValues() {
        for scale in [points, grades, decimals, letters] {
            let normalized = scale.values.map { scale.normalized($0)! }
            #expect(normalized.first == 0 && normalized.last == 1, "\(scale.id)")
            #expect(zip(normalized, normalized.dropFirst()).allSatisfy { $0 < $1 }, "\(scale.id)")
        }
    }

    @Test func invalidScalesAreRejected() {
        #expect(throws: GradeScaleError.emptyRange) {
            try GradeScale(id: "x", domain: .integers(3...3), direction: .higherIsBetter)
        }
        #expect(throws: GradeScaleError.emptyRange) {
            try GradeScale(id: "x", domain: .rationals(min: 2, max: 1, step: 1), direction: .higherIsBetter)
        }
        #expect(throws: GradeScaleError.nonPositiveStep) {
            try GradeScale(id: "x", domain: .rationals(min: 0, max: 1, step: 0), direction: .higherIsBetter)
        }
        #expect(throws: GradeScaleError.stepDoesNotDivideRange) {
            try GradeScale(id: "x", domain: .rationals(min: 0, max: 1, step: Rational(2, 5)!), direction: .higherIsBetter)
        }
        #expect(throws: GradeScaleError.emptySymbols) {
            try GradeScale(id: "x", domain: .symbols(["A"]), direction: .higherIsBetter)
        }
        #expect(throws: GradeScaleError.duplicateSymbols) {
            try GradeScale(id: "x", domain: .symbols(["A", "B", "A"]), direction: .higherIsBetter)
        }
    }

    @Test func formattingFollowsTheLocale() {
        let de = Locale(identifier: "de_DE")
        let en = Locale(identifier: "en_US")
        #expect(points.format(.integer(13), locale: de) == "13")
        #expect(decimals.format(.rational(Rational(13, 10)!), locale: de) == "1,3")
        #expect(decimals.format(.rational(Rational(13, 10)!), locale: en) == "1.3")
        #expect(decimals.format(.rational(2), locale: de) == "2,0")
        #expect(letters.format(.symbol("B"), locale: de) == "B")
        let percent = try! GradeScale(
            id: "test.percent", domain: .rationals(min: 0, max: 100, step: Rational(1, 2)!),
            direction: .higherIsBetter)
        #expect(percent.format(.rational(Rational(175, 2)!), locale: de) == "87,5")
        #expect(percent.format(.rational(90), locale: de) == "90,0")
    }
}

@Suite struct GradeValueTests {
    @Test func roundTripsAllCases() throws {
        let values: [GradeValue] = [.integer(13), .rational(Rational(13, 10)!), .symbol("B")]
        for value in values {
            let data = try JSONCoding.makeEncoder().encode(value)
            #expect(try JSONCoding.makeDecoder().decode(GradeValue.self, from: data) == value)
        }
    }

    @Test func storedFormIsStable() throws {
        let decoder = JSONCoding.makeDecoder()
        #expect(try decoder.decode(GradeValue.self, from: Data(#"{"type":"integer","value":5}"#.utf8)) == .integer(5))
        #expect(try decoder.decode(GradeValue.self, from: Data(#"{"type":"symbol","value":"A"}"#.utf8)) == .symbol("A"))
        #expect(try decoder.decode(GradeValue.self, from: Data(#"{"type":"rational","value":{"n":1,"d":2}}"#.utf8))
            == .rational(Rational(1, 2)!))
        let encoded = String(decoding: try JSONCoding.makeEncoder().encode(GradeValue.integer(5)), as: UTF8.self)
        #expect(encoded.contains("\"type\" : \"integer\"") && encoded.contains("\"value\" : 5"))
    }

    @Test func unknownOrMalformedFormsAreRejected() {
        let decoder = JSONCoding.makeDecoder()
        for bad in [#"{"type":"percent","value":5}"#, #"{"type":"integer"}"#, #"{"type":"integer","value":"5"}"#] {
            #expect(throws: DecodingError.self) { try decoder.decode(GradeValue.self, from: Data(bad.utf8)) }
        }
    }

    @Test func numericValue() {
        #expect(GradeValue.integer(7).numericValue == Rational(7))
        #expect(GradeValue.rational(Rational(3, 2)!).numericValue == Rational(3, 2)!)
        #expect(GradeValue.symbol("A").numericValue == nil)
    }

    @Test func estimateIsASeparateType() {
        #expect(GradeEstimate(.integer(9))?.value == Rational(9))
        #expect(GradeEstimate(.symbol("A")) == nil)
        let estimate = GradeEstimate(Rational(19, 2)!)
        #expect(estimate.displayValue == 9.5)
    }
}

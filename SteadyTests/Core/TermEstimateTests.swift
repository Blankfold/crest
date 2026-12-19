import Foundation
import Testing
@testable import SteadyCore

@Suite struct TermEstimateTests {
    let points = try! GradeScale(id: "points", domain: .integers(0...15), direction: .higherIsBetter)
    let letters = try! GradeScale(id: "letters", domain: .symbols(["F", "E", "D", "C", "B", "A"]), direction: .higherIsBetter)

    func entry(_ grade: Int, _ weight: Rational = .one) -> TermEstimateInput.Entry {
        .init(grade: .integer(grade), weight: weight)
    }

    @Test func weightedMeanIsExact() {
        let input = TermEstimateInput(entries: [entry(10), entry(11, Rational(1, 2)!), entry(13)])
        // (10 + 5.5 + 13) / 2.5 = 28.5 / 2.5 = 57/5
        #expect(input.weightedMean(on: points) == GradeEstimate(Rational(57, 5)!))
        // Thirds stay thirds: (10 + 11 + 11) / 3.
        #expect(TermEstimateInput(entries: [entry(10), entry(11), entry(11)]).weightedMean(on: points)
                == GradeEstimate(Rational(32, 3)!))
    }

    @Test func noBasisGivesNil() {
        #expect(TermEstimateInput(entries: []).weightedMean(on: points) == nil)
        #expect(TermEstimateInput(entries: [entry(10, .zero)]).weightedMean(on: points) == nil)
        #expect(TermEstimateInput(entries: []).mean(on: points) == nil)
    }

    @Test func unusableEntriesAreLeftOut() {
        let input = TermEstimateInput(entries: [
            entry(12),
            entry(10, .zero),                                   // weight 0: doesn't count
            entry(9, Rational(-1)),                             // negative weight: ignored
            entry(16),                                          // not on the scale
            .init(grade: .symbol("A"), weight: .one),           // wrong case for this scale
        ])
        #expect(input.weightedMean(on: points) == GradeEstimate(Rational(12)))
        #expect(input.mean(on: points) == GradeEstimate(Rational(12)))
    }

    @Test func symbolScalesHaveNoNumericEstimate() {
        let input = TermEstimateInput(entries: [.init(grade: .symbol("A"), weight: .one)])
        #expect(input.weightedMean(on: letters) == nil)
    }

    @Test func overflowGivesNilInsteadOfAWrongValue() {
        let huge = Rational(Int.max / 2)
        let input = TermEstimateInput(entries: [entry(15, huge), entry(15, huge), entry(15, huge)])
        #expect(input.weightedMean(on: points) == nil)
    }
}

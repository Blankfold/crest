import Foundation
import Testing
@testable import SteadyCore

@Suite("Spearman rank correlation (M10)")
struct SpearmanTests {
    private func spearman(_ ranksOfY: [Int]) -> Spearman {
        Spearman(x: ranksOfY.indices.map { Double($0 + 1) }, y: ranksOfY.map(Double.init))
    }

    @Test("Perfect agreement and perfect opposition")
    func perfect() {
        let up = Spearman(x: [1, 2, 3, 4, 5], y: [10, 20, 30, 40, 50])
        #expect(up.rho == 1)
        #expect(up.direction == .positive)
        #expect(up.strength == .clear)
        let down = Spearman(x: [1, 2, 3, 4, 5], y: [50, 40, 30, 20, 10])
        #expect(down.rho == -1)
        #expect(down.direction == .negative)
        #expect(down.strength == .clear)
    }

    @Test("Ties share their average rank (hand-computed)")
    func ties() {
        // x ranks 1, 2.5, 2.5, 4, 5 and y ranks 1, 3, 2, 5, 4: Pearson of the ranks.
        let result = Spearman(x: [1, 2, 2, 3, 4], y: [1, 3, 2, 5, 4])
        #expect(Spearman.doubledRanks([1, 2, 2, 3, 4]) == [2, 5, 5, 8, 10])
        // By hand: ranks centred on 3 give cov 8.5 and variances 9.5 and 10, so 8.5 / √95 = 0.87208…
        #expect(abs(result.rho - 0.872081599272381) < 1e-12)
        #expect(result.strength == .clear)
    }

    @Test("Without spread there is no link, not an error")
    func noSpread() {
        let flat = Spearman(x: [3, 3, 3, 3], y: [1, 2, 3, 4])
        #expect(flat.rho == 0)
        #expect(flat.direction == nil)
        #expect(flat.strength == .none)
        let single = Spearman(x: [1], y: [1])
        #expect(single.strength == .none)
    }

    @Test("Values that differ only by float noise are tied")
    func floatNoise() {
        let ranks = Spearman.doubledRanks([0.1 + 0.2, 0.3, 1])
        #expect(ranks == [3, 3, 6])
    }

    // With no ties, rho = 1 − 6·Σd² / (n(n² − 1)). These permutations of 1…n have a chosen Σd².
    // Evaluated naively in floating point, 1 − 6·132/990 is 0.19999999999999996: the words must
    // not depend on how a Double happens to round.

    @Test("Exactly 0.2 is a weak tendency, although the textbook formula in floating point is below it")
    func exactlyPointTwo() {
        #expect(1 - 6 * 132.0 / 990 < 0.2)
        let result = spearman([1, 8, 2, 7, 9, 4, 6, 10, 3, 5])
        #expect(abs(result.rho - 0.2) < 1e-12)
        #expect(result.strength == .weak)
        #expect(result.direction == .positive)
    }

    @Test("Just below and above 0.2")
    func aroundPointTwo() {
        // Σd² = 134: ρ = 0.1879; Σd² = 130: ρ = 0.2121 (n = 10).
        #expect(spearman([6, 8, 1, 3, 9, 5, 2, 7, 4, 10]).strength == .none)
        #expect(spearman([2, 1, 9, 8, 10, 5, 3, 4, 6, 7]).strength == .weak)
    }

    @Test("Exactly 0.4 is clear; just below is weak")
    func aroundPointFour() {
        // n = 15: Σd² = 336 gives exactly 0.4, 338 gives 0.3964, 334 gives 0.4036.
        #expect(spearman([1, 4, 3, 15, 2, 14, 9, 10, 8, 6, 7, 12, 13, 5, 11]).strength == .clear)
        #expect(spearman([5, 1, 2, 11, 3, 14, 4, 15, 13, 10, 9, 6, 7, 12, 8]).strength == .weak)
        #expect(spearman([6, 5, 3, 10, 4, 7, 13, 2, 15, 11, 1, 8, 12, 14, 9]).strength == .clear)
    }

    @Test("The direction follows the sign, also for a weak link")
    func negativeWeak() {
        // The mirror image of the exact-0.2 case: still weak, now negative.
        let mirrored = Spearman(
            x: (1...10).map(Double.init), y: [1, 8, 2, 7, 9, 4, 6, 10, 3, 5].map { Double(11 - $0) })
        #expect(mirrored.strength == .weak)
        #expect(mirrored.direction == .negative)
    }
}

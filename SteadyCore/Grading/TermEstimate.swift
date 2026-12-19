/// The graded work of one course in one term, for its estimate (PLAN D-03).
public struct TermEstimateInput: Sendable, Hashable {
    public struct Entry: Sendable, Hashable {
        public var grade: GradeValue
        public var weight: Rational

        public init(grade: GradeValue, weight: Rational) {
            self.grade = grade
            self.weight = weight
        }
    }

    public var entries: [Entry]

    public init(entries: [Entry]) {
        self.entries = entries
    }

    /// Σ(weight × grade) / Σ weight, exact.
    ///
    /// Only entries that are numeric, valid on `scale` and have a positive weight take part
    /// (weight 0 means "doesn't count"). `nil` when none do, or on arithmetic overflow:
    /// no basis is better than a wrong value.
    public func weightedMean(on scale: GradeScale) -> GradeEstimate? {
        var weightedSum = Rational.zero
        var totalWeight = Rational.zero
        for (value, weight) in usable(on: scale) {
            guard let product = value.multiplied(by: weight),
                let sum = weightedSum.adding(product),
                let total = totalWeight.adding(weight)
            else { return nil }
            weightedSum = sum
            totalWeight = total
        }
        guard totalWeight > .zero, let mean = weightedSum.divided(by: totalWeight) else { return nil }
        return GradeEstimate(mean)
    }

    /// The plain mean of the usable entries, ignoring weights (for profiles without weighting).
    public func mean(on scale: GradeScale) -> GradeEstimate? {
        let values = usable(on: scale).map(\.value)
        guard !values.isEmpty, let sum = values.checkedSum(),
            let mean = sum.divided(by: Rational(values.count))
        else { return nil }
        return GradeEstimate(mean)
    }

    private func usable(on scale: GradeScale) -> [(value: Rational, weight: Rational)] {
        entries.compactMap { entry in
            guard entry.weight > .zero, scale.isValid(entry.grade),
                let value = entry.grade.numericValue
            else { return nil }
            return (value, entry.weight)
        }
    }
}

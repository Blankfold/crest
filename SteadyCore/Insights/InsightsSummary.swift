import Foundation

/// What Insights says about the eligible exams (PLAN §8). Words, never a precise-looking number.
public enum InsightsSummary: Sendable, Equatable {
    /// Fewer than `InsightsRules.minimumExams` exams: no line, no number.
    case notEnoughData(count: Int, needed: Int)
    case finding(InsightsFinding)

    public init(points: [InsightsPoint]) {
        guard points.count >= InsightsRules.minimumExams else {
            self = .notEnoughData(count: points.count, needed: InsightsRules.minimumExams)
            return
        }
        let spearman = Spearman(x: points.map(\.studyTime), y: points.map(\.result))
        self = .finding(
            InsightsFinding(
                count: points.count, strength: spearman.strength, direction: spearman.direction,
                rho: spearman.rho, split: MedianSplit(points)))
    }
}

public struct InsightsFinding: Sendable, Equatable {
    public var count: Int
    public var strength: Spearman.Strength
    /// `nil` when there is no spread to correlate.
    public var direction: Spearman.Direction?
    /// For tests and nothing else: the screen shows only words.
    public var rho: Double
    /// `nil` when one side of the median is empty.
    public var split: MedianSplit?
}

/// The exams above the median of study time against those at or below it.
public struct MedianSplit: Sendable, Equatable {
    public struct Group: Sendable, Equatable {
        public var count: Int
        /// Mean result on the 0…1 scale.
        public var meanResult: Double
    }

    public var medianStudyTime: TimeInterval
    public var above: Group
    public var atOrBelow: Group

    /// `nil` if either group is empty (all study times equal).
    public init?(_ points: [InsightsPoint]) {
        guard !points.isEmpty else { return nil }
        let times = points.map(\.studyTime).sorted()
        let middle = times.count / 2
        let median = times.count.isMultiple(of: 2) ? (times[middle - 1] + times[middle]) / 2 : times[middle]
        let above = points.filter { $0.studyTime > median }
        let atOrBelow = points.filter { $0.studyTime <= median }
        guard !above.isEmpty, !atOrBelow.isEmpty else { return nil }
        func group(_ points: [InsightsPoint]) -> Group {
            Group(count: points.count, meanResult: points.map(\.result).reduce(0, +) / Double(points.count))
        }
        medianStudyTime = median
        self.above = group(above)
        self.atOrBelow = group(atOrBelow)
    }
}

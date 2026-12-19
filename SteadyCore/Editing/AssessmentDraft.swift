import Foundation

/// The exam editor's working copy of an assessment.
public struct AssessmentDraft: Sendable, Equatable {
    public var assessment: Assessment
    public let isNew: Bool

    public init(editing assessment: Assessment) {
        self.assessment = assessment
        isNew = false
    }

    /// A new exam a week from today, of the profile's first kind.
    public init(subjectID: SubjectID, profile: some GradingProfile, clock: some Clock) {
        let inAWeek = clock.calendar.date(byAdding: .day, value: 7, to: clock.now) ?? clock.now
        let kind = profile.assessmentKinds.first
        assessment = Assessment(
            subjectID: subjectID, kindKey: kind?.key ?? "", date: clock.calendar.noon(of: inAWeek),
            isStudyTarget: kind?.isStudyTarget ?? true)
        isNew = true
    }

    /// Changing the kind takes over the new kind's "study target" default.
    public mutating func setKind(_ key: String, profile: some GradingProfile) {
        guard key != assessment.kindKey else { return }
        assessment.kindKey = key
        if let kind = profile.assessmentKind(key) { assessment.isStudyTarget = kind.isStudyTarget }
    }

    /// The assessment to store: the day at noon, an empty title as none.
    public func result(calendar: Calendar) -> Assessment {
        var result = assessment
        result.date = calendar.noon(of: result.date)
        let title = result.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        result.title = title?.isEmpty == false ? title : nil
        return result
    }

    /// The weights the editor offers (0 = doesn't count), plus the current one if it is
    /// something else (e.g. from an import).
    public var weightChoices: [Rational] {
        let standard = [(0, 1), (1, 4), (1, 2), (1, 1), (3, 2), (2, 1), (3, 1)]
            .compactMap { Rational($0.0, $0.1) }
        guard let weight = assessment.weight, !standard.contains(weight) else { return standard }
        return (standard + [weight]).sorted()
    }
}

extension AssessmentDraft: Identifiable {
    public var id: AssessmentID { assessment.id }
}

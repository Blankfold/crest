/// The order of the onboarding steps and when the user may move on (PLAN §7.1). Pure, so the
/// step navigation is testable without the app.
public struct OnboardingFlow: Sendable, Equatable {
    public enum Step: Int, CaseIterable, Sendable {
        case language
        case profile
        case setup
        case exams
        case notifications
        case launchAtLogin
    }

    public private(set) var step: Step

    /// - Parameter languageChosen: the language step was already confirmed, e.g. before the
    ///   relaunch that applies it (R-UI-1), so onboarding resumes at the next step.
    public init(languageChosen: Bool) {
        step = languageChosen ? .profile : .language
    }

    public var isFirst: Bool { step == Step.allCases.first }
    public var isLast: Bool { step == Step.allCases.last }

    /// Only the setup step can hold the user back, and only for issues the profile marks as
    /// blocking. Other errors and warnings are shown but don't stop them.
    public func canContinue(issues: [SetupIssue]) -> Bool {
        step != .setup || !issues.contains(where: \.blocksSetup)
    }

    /// Moves to the next step; `false` if there is none or `issues` block it.
    @discardableResult
    public mutating func advance(issues: [SetupIssue] = []) -> Bool {
        guard canContinue(issues: issues), let next = Step(rawValue: step.rawValue + 1) else {
            return false
        }
        step = next
        return true
    }

    public mutating func back() {
        if let previous = Step(rawValue: step.rawValue - 1) { step = previous }
    }
}

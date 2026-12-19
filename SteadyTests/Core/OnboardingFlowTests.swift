import Testing
@testable import SteadyCore

/// Onboarding step navigation and the language preselection (PLAN §7.1).
@Suite struct OnboardingFlowTests {
    typealias Step = OnboardingFlow.Step

    private func issue(_ severity: SetupIssue.Severity, blocks: Bool) -> SetupIssue {
        SetupIssue(severity: severity, message: "x", ruleRefs: [], blocksSetup: blocks)
    }

    @Test func walksThroughEveryStepInOrder() {
        var flow = OnboardingFlow(languageChosen: false)
        var seen = [flow.step]
        while flow.advance() { seen.append(flow.step) }
        #expect(seen == [.language, .profile, .setup, .exams, .notifications, .launchAtLogin])
        #expect(flow.isLast && !flow.isFirst)
    }

    @Test func goesBackButNotBeforeTheStart() {
        var flow = OnboardingFlow(languageChosen: false)
        flow.back()
        #expect(flow.step == .language && flow.isFirst)
        flow.advance()
        flow.advance()
        flow.back()
        #expect(flow.step == .profile)
    }

    @Test func resumesAfterTheLanguageRelaunch() {
        var flow = OnboardingFlow(languageChosen: true)
        #expect(flow.step == .profile)
        flow.back()
        #expect(flow.step == .language)
    }

    @Test func onlyBlockingIssuesHoldTheSetupStep() {
        var flow = OnboardingFlow(languageChosen: true)
        let blocking = [issue(.error, blocks: true)]
        // Issues don't matter outside the setup step.
        let toSetup = flow.advance(issues: blocking)
        #expect(toSetup)
        #expect(flow.step == .setup)
        #expect(!flow.canContinue(issues: blocking))
        let pastSetup = flow.advance(issues: blocking)
        #expect(!pastSetup)
        #expect(flow.step == .setup)
        let other = [issue(.error, blocks: false), issue(.warning, blocks: false)]
        #expect(flow.canContinue(issues: other))
        let onwards = flow.advance(issues: other)
        #expect(onwards)
        #expect(flow.step == .exams)
    }

    @Test(arguments: [
        (["de-DE", "en-US"], AppLanguage.german), (["de_CH"], .german), (["en-GB", "de"], .english),
        (["fr-FR", "de-AT"], .german), (["fr"], .english), ([], .english),
    ])
    func languageIsPreselectedFromTheSystem(preferred: [String], expected: AppLanguage) {
        #expect(AppLanguage(preferred: preferred) == expected)
    }

    @Test func languagesNameThemselves() {
        #expect(AppLanguage.english.nativeName == "English")
        #expect(AppLanguage.german.nativeName.hasPrefix("Deu"))
    }
}

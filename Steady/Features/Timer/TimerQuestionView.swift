import SteadyCore
import SwiftUI

/// The timer's questions (PLAN §7.2, K-3): after sleep or quit, and for a session over six
/// hours. Shown in the popover and on top of the main window until answered.
struct TimerQuestionView: View {
    let model: AppModel
    let question: TimerQuestion
    @State private var end = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(title)
                .font(SteadyFont.sectionTitle)
                .foregroundStyle(SteadyColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(message)
                .font(SteadyFont.label)
                .foregroundStyle(SteadyColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            switch question {
            case .gap(let since):
                HStack(spacing: Spacing.s) {
                    Button("Keep") { model.answerGap(keep: true) }
                        .buttonStyle(.steadyPrimary)
                    Button("End at \(since.formatted(date: .omitted, time: .shortened))") {
                        model.answerGap(keep: false)
                    }
                    .buttonStyle(.steadySecondary)
                }
            case .longSession(let suggestedEnd):
                DatePicker("End at", selection: $end, in: range, displayedComponents: [.date, .hourAndMinute])
                    .onAppear { end = suggestedEnd }
                HStack(spacing: Spacing.s) {
                    Button("Keep All") { model.answerLongSession(endingAt: nil) }
                        .buttonStyle(.steadyPrimary)
                    Button("End Then") { model.answerLongSession(endingAt: end) }
                        .buttonStyle(.steadySecondary)
                    Button("Not Now") { model.dismissTimerQuestion() }
                        .buttonStyle(.steadySecondary)
                }
            }
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SteadyColor.raised, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private var title: LocalizedStringKey {
        switch question {
        case .gap: "Were you studying while your Mac was asleep?"
        case .longSession: "This session is over six hours."
        }
    }

    private var message: LocalizedStringKey {
        switch question {
        case .gap(let since):
            "The timer kept running, but Steady heard nothing from your Mac after \(since.formatted(date: .omitted, time: .shortened))."
        case .longSession:
            "Keep all of it, or choose when you stopped studying."
        }
    }

    /// From the session's start to now.
    private var range: ClosedRange<Date> {
        let now = model.clock.now
        let start = model.timer?.intervals(at: now).first?.start ?? now
        return min(start, now)...now
    }
}

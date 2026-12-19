import SteadyCore
import SwiftUI

/// §7.3 Upcoming: past exams without a grade on top, then future exams by week.
struct UpcomingView: View {
    let context: ExamContext

    var body: some View {
        // Exams drop off at their time and countdowns change at midnight.
        TimelineView(.everyMinute) { _ in
            let groups = groups
            if groups.isEmpty {
                EmptyStateView(
                    title: context.workspace.assessments.isEmpty ? "No exams yet" : "No upcoming exams",
                    message: "Exams you add show up here, with a countdown.",
                    systemImage: "calendar")
            } else {
                ExamList(context: context, groups: groups) { EmptyView() }
            }
        }
    }

    private var groups: [ExamGroup] {
        let clock = SystemClock()
        var groups: [ExamGroup] = []
        let needing = ExamSchedule.needingGrade(context.workspace, clock: clock)
        if !needing.isEmpty {
            groups.append(ExamGroup(
                id: "needsGrade", title: Text("Needs a grade"), kind: .needsGrade, exams: needing))
        }
        groups += ExamSchedule.upcoming(context.workspace, clock: clock).map { week in
            ExamGroup(
                id: "week-\(week.start.timeIntervalSinceReferenceDate)", title: title(of: week.start, clock: clock),
                kind: .upcoming, exams: week.exams)
        }
        return groups
    }

    private func title(of week: Date, clock: SystemClock) -> Text {
        let calendar = clock.calendar
        if calendar.isDate(week, equalTo: clock.now, toGranularity: .weekOfYear) {
            return Text("This week")
        }
        if let next = calendar.date(byAdding: .weekOfYear, value: 1, to: clock.now),
            calendar.isDate(week, equalTo: next, toGranularity: .weekOfYear) {
            return Text("Next week")
        }
        return Text("Week of \(week.formatted(.dateTime.day().month(.wide)))")
    }
}

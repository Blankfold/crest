import Foundation

/// The evening-before reminders (PLAN D-45): which exams get one and when it fires. The pure
/// part; the app turns the result into local notifications.
public enum ReminderSchedule {
    /// The system keeps at most 64 pending local notifications; Steady plans the next 60.
    public static let maxPending = 60

    public struct Item: Sendable, Equatable, Identifiable {
        public var id: AssessmentID
        /// The evening before the exam, at the reminder time.
        public var fireDate: Date
        /// The same moment as wall-clock components (no time zone), for a calendar trigger:
        /// it fires at that time of day wherever the Mac is by then.
        public var fireComponents: DateComponents
    }

    /// Minutes after midnight, 0…1439.
    public static func clamped(minutes: Int) -> Int { min(max(minutes, 0), 24 * 60 - 1) }

    /// One reminder per exam that is a study target, isn't cancelled, has no grade yet and
    /// whose evening is still ahead, soonest first (ties in creation order), at most
    /// `maxPending`. An exam whose evening has passed gets none: no late reminders.
    ///
    /// The evening is the previous calendar day at `minutes` after midnight in the clock's
    /// time zone, so daylight saving never shifts it by an hour.
    public static func items(_ workspace: Workspace, minutes: Int, clock: some Clock) -> [Item] {
        let calendar = clock.calendar
        let minutes = clamped(minutes: minutes)
        let now = clock.now
        let items: [(offset: Int, item: Item)] = workspace.assessments.enumerated().compactMap { offset, exam in
            guard exam.isStudyTarget, !exam.isCancelled, exam.grade == nil else { return nil }
            let day = calendar.startOfDay(for: exam.date)
            guard let before = calendar.date(byAdding: .day, value: -1, to: day),
                let fire = calendar.date(
                    bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: before,
                    matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward),
                fire > now
            else { return nil }
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            return (offset, Item(id: exam.id, fireDate: fire, fireComponents: components))
        }
        return items
            .sorted { ($0.item.fireDate, $0.offset) < ($1.item.fireDate, $1.offset) }
            .prefix(maxPending)
            .map(\.item)
    }
}

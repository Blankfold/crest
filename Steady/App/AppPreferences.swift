import Foundation

/// Preferences kept in `UserDefaults`, not in the data file (PLAN §4.3).
enum AppPreferences {
    static let languageChosen = "languageChosen"
    static let onboardingDone = "onboardingDone"
    /// The evening-before reminder (D-45), scheduled by `ReminderService`.
    static let reminderEnabled = "reminder.enabled"
    /// Minutes after midnight.
    static let reminderMinutes = "reminder.minutes"
    static let defaultReminderMinutes = 19 * 60
    /// The menu bar label's short mode: `4d`, `● 0:42` (D-44).
    static let menuBarShort = "menuBar.short"

    /// A binding-friendly view of the reminder time: today at that time of day.
    static func date(minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
    }

    static func minutes(of date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}

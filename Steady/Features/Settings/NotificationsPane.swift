import SwiftUI

/// The evening-before reminder (D-45). `ReminderService` schedules from these two settings.
struct NotificationsPane: View {
    @AppStorage(AppPreferences.reminderEnabled) private var isOn = false
    @AppStorage(AppPreferences.reminderMinutes) private var minutes = AppPreferences.defaultReminderMinutes

    var body: some View {
        ReminderControls(isOn: $isOn, minutes: $minutes)
            .padding(Spacing.xl)
            .frame(width: 460, alignment: .leading)
    }
}

import Foundation
import SteadyCore

extension MenuBarStrings {
    /// The menu bar label's words in the app's language, from the string catalog.
    static var current: MenuBarStrings {
        MenuBarStrings(
            today: String(localized: "menubar.today", defaultValue: "today"),
            tomorrow: String(localized: "menubar.tomorrow", defaultValue: "tomorrow"),
            days: String(localized: "menubar.days", defaultValue: "%lldd"),
            locale: .current)
    }
}

/// How study time and countdowns read in the app's language.
enum StudyText {
    /// "1 hr, 20 min" / "1 Std., 20 Min."; whole minutes, rounded down.
    static func duration(_ interval: TimeInterval) -> String {
        Duration.seconds(max(0, interval)).formatted(
            .units(allowed: [.hours, .minutes], width: .abbreviated, maximumUnitCount: 2, zeroValueUnits: .hide,
                   fractionalPart: .hide(rounded: .down)))
    }

    /// Spoken form for VoiceOver: "1 hour, 20 minutes".
    static func spokenDuration(_ interval: TimeInterval) -> String {
        Duration.seconds(max(0, interval)).formatted(
            .units(allowed: [.hours, .minutes], width: .wide, maximumUnitCount: 2, zeroValueUnits: .hide,
                   fractionalPart: .hide(rounded: .down)))
    }

    /// The running timer as a clock: 0:42:13.
    static func clock(_ interval: TimeInterval) -> String {
        Duration.seconds(Int(max(0, interval))).formatted(.time(pattern: .hourMinuteSecond))
    }

    /// "today", "tomorrow", "in 4 days", in the app's language.
    static func countdown(days: Int) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        formatter.unitsStyle = .full
        return formatter.localizedString(from: DateComponents(day: days))
    }

    /// "Mon, 21.12." style day of an exam or session.
    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day(.twoDigits).month(.twoDigits))
    }
}
